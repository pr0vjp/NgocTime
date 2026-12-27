import SwiftUI
import AVFoundation

struct MainCameraView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var locationManager: LocationManager
    @StateObject private var cameraService = CameraService()
    @StateObject private var orientationManager = DeviceOrientationManager()
    @StateObject private var clockTicker = ClockTicker()

    private var effectiveOrientation: DeviceCaptureOrientation {
        appState.captureSettings.autoRotateWatermark ? orientationManager.orientation : .portrait
    }

    private var isAnySheetPresented: Bool {
        showTemplatePicker || showEditorSheet || showQuickMapPicker || showPhotoImport || showMediaPreview || showSettings
    }

    @State private var showTemplatePicker = false
    @State private var showEditorSheet = false
    @State private var showQuickMapPicker = false
    @State private var showPhotoImport = false
    @State private var showMediaPreview = false
    @State private var showSettings = false
    @State private var showFilterStrip = false
    @State private var showQuickNoteAlert = false
    @State private var quickNoteDraft = ""

    @State private var shutterFlashOpacity: Double = 0
    @State private var focusIndicatorPoint: CGPoint?
    @State private var focusIndicatorOpacity: Double = 0
    @State private var videoRecordStartStampDate: Date = Date()

    // Hẹn giờ chụp ảnh
    @State private var countdownRemaining: Int = 0
    @State private var countdownTimer: Timer?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                viewfinderArea
                if showFilterStrip && !cameraService.isRecording {
                    filterAndExposureBar
                }
                quickChipsBar
                bottomControlsArea
            }

            // Lớp phủ tiến độ khi đóng dấu video
            if appState.isProcessingMedia {
                Color.black.opacity(0.68).ignoresSafeArea()
                VStack(spacing: 14) {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: Color(hex: appState.config.accentHex)))
                        .scaleEffect(1.35)
                    Text(appState.processingLabel.isEmpty ? "Đang xử lý..." : appState.processingLabel)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 26)
                .padding(.vertical, 20)
                .background(Color(white: 0.14).opacity(0.95))
                .cornerRadius(16)
            }

            // Toast thông báo
            if let toast = appState.statusBannerMessage {
                VStack {
                    Spacer().frame(height: 62)
                    Text(toast)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color(hex: appState.config.accentHex))
                        .clipShape(Capsule())
                        .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(.easeInOut(duration: 0.2), value: appState.statusBannerMessage)
            }
        }
        .onAppear {
            locationManager.setHeadingNeeded(appState.config.showCompass || appState.config.template == .compassRadar)
            locationManager.setPaused(false)
            locationManager.requestAndStart()
            cameraService.checkPermissionsAndConfigure()
            orientationManager.start()
            clockTicker.start()
            appState.refreshMiniMapAndWeatherIfNeeded(locationManager: locationManager)
        }
        .onDisappear {
            cancelCountdown()
            clockTicker.stop()
            orientationManager.stop()
            locationManager.setPaused(true)
            cameraService.stopSession()
        }
        .onChange(of: isAnySheetPresented) { presented in
            // Tạm dừng đồng hồ, cảm biến xoay & GPS/la bàn khi đang mở Sheet (Sửa dấu / Chọn Logo / Album...)
            // để màn hình phụ và PhotosPicker hoàn toàn tĩnh, không bao giờ bị nháy!
            if presented {
                clockTicker.stop()
                orientationManager.stop()
                locationManager.setPaused(true)
            } else {
                locationManager.setHeadingNeeded(appState.config.showCompass || appState.config.template == .compassRadar)
                locationManager.setPaused(false)
                orientationManager.start()
                clockTicker.start()
            }
        }
        .onChange(of: appState.config.showCompass) { _ in
            locationManager.setHeadingNeeded(appState.config.showCompass || appState.config.template == .compassRadar)
        }
        .onChange(of: appState.config.template) { _ in
            locationManager.setHeadingNeeded(appState.config.showCompass || appState.config.template == .compassRadar)
        }
        .onChange(of: locationManager.currentLocation) { _ in
            appState.refreshMiniMapAndWeatherIfNeeded(locationManager: locationManager)
        }
        .onChange(of: appState.config.useManualLocation) { _ in
            appState.refreshMiniMapAndWeatherIfNeeded(locationManager: locationManager)
        }
        .onChange(of: appState.config.manualLatitude) { _ in
            appState.refreshMiniMapAndWeatherIfNeeded(locationManager: locationManager)
        }
        .onChange(of: appState.config.manualLongitude) { _ in
            appState.refreshMiniMapAndWeatherIfNeeded(locationManager: locationManager)
        }
        .onChange(of: appState.config.mapHybridStyle) { _ in
            appState.refreshMiniMapAndWeatherIfNeeded(locationManager: locationManager)
        }
        .onChange(of: appState.config.showWeather) { _ in
            appState.refreshMiniMapAndWeatherIfNeeded(locationManager: locationManager)
        }
        .sheet(isPresented: $showTemplatePicker) {
            TemplatePickerSheet()
        }
        .sheet(isPresented: $showEditorSheet) {
            WatermarkEditorSheet()
        }
        .sheet(isPresented: $showPhotoImport) {
            PhotoImportView()
        }
        .sheet(isPresented: $showMediaPreview) {
            MediaPreviewSheet()
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
        }
        .sheet(isPresented: $showQuickMapPicker) {
            MapLocationPickerView(
                initialLatitude: appState.config.useManualLocation ? appState.config.manualLatitude : (locationManager.currentLocation?.coordinate.latitude ?? 10.776889),
                initialLongitude: appState.config.useManualLocation ? appState.config.manualLongitude : (locationManager.currentLocation?.coordinate.longitude ?? 106.700806),
                initialAddress: appState.config.useManualLocation ? appState.config.manualAddress : locationManager.currentAddress
            ) { lat, lon, addr in
                appState.config.useManualLocation = true
                appState.config.manualLatitude = lat
                appState.config.manualLongitude = lon
                appState.config.manualAddress = addr
                appState.refreshMiniMapAndWeatherIfNeeded(locationManager: locationManager)
                appState.showToast("Đã cập nhật vị trí dấu")
            }
        }
        .alert("Ghi chú nhanh trên ảnh", isPresented: $showQuickNoteAlert) {
            TextField("Nhập nội dung ghi chú...", text: $quickNoteDraft)
            Button("Lưu") {
                appState.config.note = quickNoteDraft
                appState.config.showNote = true
            }
            Button("Xóa ghi chú", role: .destructive) {
                appState.config.note = ""
            }
            Button("Hủy", role: .cancel) {}
        }
    }

    // MARK: - Thanh công cụ trên cùng

    private var topBar: some View {
        HStack(spacing: 10) {
            // Đèn Flash
            Button {
                appState.captureSettings.flash = appState.captureSettings.flash.next()
            } label: {
                Image(systemName: appState.captureSettings.flash.iconName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(appState.captureSettings.flash == .on ? Color(hex: appState.config.accentHex) : .white)
                    .frame(width: 34, height: 34)
                    .rotationEffect(.degrees(effectiveOrientation.uiRotationDegrees))
                    .animation(.easeInOut(duration: 0.25), value: effectiveOrientation)
            }

            // Hẹn giờ
            Button {
                appState.captureSettings.timer = appState.captureSettings.timer.next()
            } label: {
                HStack(spacing: 2) {
                    Image(systemName: "timer")
                        .font(.system(size: 15, weight: .semibold))
                    if appState.captureSettings.timer != .off {
                        Text(appState.captureSettings.timer.label)
                            .font(.system(size: 10, weight: .bold))
                    }
                }
                .foregroundColor(appState.captureSettings.timer != .off ? Color(hex: appState.config.accentHex) : .white.opacity(0.85))
                .frame(minWidth: 34, minHeight: 34)
                .rotationEffect(.degrees(effectiveOrientation.uiRotationDegrees))
                .animation(.easeInOut(duration: 0.25), value: effectiveOrientation)
            }

            // Tỷ lệ khung hình
            Button {
                let all = AspectRatioOption.allCases
                if let idx = all.firstIndex(of: appState.captureSettings.aspectRatio) {
                    appState.captureSettings.aspectRatio = all[(idx + 1) % all.count]
                }
            } label: {
                Text(appState.captureSettings.aspectRatio.label)
                    .font(.caption2.weight(.bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.16))
                    .clipShape(Capsule())
                    .rotationEffect(.degrees(effectiveOrientation.uiRotationDegrees))
                    .animation(.easeInOut(duration: 0.25), value: effectiveOrientation)
            }

            // Bộ lọc màu & EV
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showFilterStrip.toggle()
                }
            } label: {
                Image(systemName: "camera.filters")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor((showFilterStrip || appState.captureSettings.filter != .original) ? Color(hex: appState.config.accentHex) : .white.opacity(0.85))
                    .frame(width: 34, height: 34)
                    .rotationEffect(.degrees(effectiveOrientation.uiRotationDegrees))
                    .animation(.easeInOut(duration: 0.25), value: effectiveOrientation)
            }

            // Lưới 3x3
            Button {
                appState.captureSettings.showGrid.toggle()
            } label: {
                Image(systemName: "grid")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(appState.captureSettings.showGrid ? Color(hex: appState.config.accentHex) : .white.opacity(0.65))
                    .frame(width: 32, height: 32)
                    .rotationEffect(.degrees(effectiveOrientation.uiRotationDegrees))
                    .animation(.easeInOut(duration: 0.25), value: effectiveOrientation)
            }

            Spacer()

            // Đảo camera
            Button {
                cameraService.switchCamera()
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 34, height: 34)
                    .rotationEffect(.degrees(effectiveOrientation.uiRotationDegrees))
                    .animation(.easeInOut(duration: 0.25), value: effectiveOrientation)
            }
            .disabled(cameraService.isRecording)

            // Cài đặt
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 34, height: 34)
                    .rotationEffect(.degrees(effectiveOrientation.uiRotationDegrees))
                    .animation(.easeInOut(duration: 0.25), value: effectiveOrientation)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.black.opacity(0.92))
    }

    // MARK: - Khung ngắm trung tâm

    private var viewfinderArea: some View {
        GeometryReader { geo in
            let maxW = geo.size.width
            let maxH = geo.size.height
            let targetRatio = appState.captureSettings.aspectRatio.portraitWidthOverHeight
            let fittedSize = fitSize(maxW: maxW, maxH: maxH, aspect: targetRatio)

            ZStack {
                Color.black

                ZStack {
                    if maxW > 10 && maxH > 10 {
                        if cameraService.cameraPermissionDenied || cameraService.isSimulatorOrUnavailable {
                            cameraFallbackPlaceholder
                        } else {
                            CameraPreviewView(
                                session: cameraService.session,
                                onTapFocus: { devicePoint, viewPoint in
                                    cameraService.focus(at: devicePoint)
                                    showFocusBox(at: viewPoint)
                                },
                                onPinchScale: { delta in
                                    let target = max(0.5, min(6.0, cameraService.zoomFactor * delta))
                                    cameraService.setDisplayZoom(target)
                                }
                            )
                            .saturation(appState.captureSettings.filter.previewSaturation)
                            .contrast(appState.captureSettings.filter.previewContrast)
                            .brightness(appState.captureSettings.filter.previewBrightness)
                        }
                    }

                    if appState.captureSettings.showGrid {
                        GridLinesOverlay()
                            .allowsHitTesting(false)
                    }

                    // Ô vuông lấy nét
                    if let pt = focusIndicatorPoint {
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color(hex: appState.config.accentHex), lineWidth: 1.8)
                            .frame(width: 68, height: 68)
                            .position(pt)
                            .opacity(focusIndicatorOpacity)
                            .allowsHitTesting(false)
                    }

                    // Watermark NgọcTime live (tự xoay theo cảm biến máy dọc/ngang)
                    if maxW > 10 && maxH > 10 {
                        let stampData = appState.makeCurrentStampData(locationManager: locationManager, now: clockTicker.now)
                        WatermarkOverlayView(
                            data: stampData,
                            config: appState.config,
                            containerSize: fittedSize,
                            orientation: effectiveOrientation
                        ) {
                            showEditorSheet = true
                        }
                    }

                    // Số đếm ngược hẹn giờ chụp ảnh
                    if countdownRemaining > 0 {
                        VStack(spacing: 12) {
                            Text("\(countdownRemaining)")
                                .font(.system(size: 92, weight: .black, design: .rounded))
                                .foregroundColor(Color(hex: appState.config.accentHex))
                                .shadow(color: .black.opacity(0.65), radius: 10)
                            Button("Hủy") {
                                cancelCountdown()
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Color.black.opacity(0.65))
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                        }
                    }

                    // Nháy màn hình khi chụp
                    Color.white
                        .opacity(shutterFlashOpacity)
                        .allowsHitTesting(false)

                    // Huy hiệu trạng thái GPS / thời lượng quay / zoom
                    VStack {
                        HStack {
                            if cameraService.isRecording {
                                HStack(spacing: 7) {
                                    Circle()
                                        .fill(Color.red)
                                        .frame(width: 9, height: 9)
                                    Text(DateFormatters.formattedDuration(cameraService.recordingDuration))
                                        .font(.system(.subheadline, design: .monospaced).weight(.bold))
                                        .foregroundColor(.white)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.68))
                                .clipShape(Capsule())
                            } else {
                                statusPill
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 10)

                        Spacer()

                        if cameraService.currentPosition == .back && !cameraService.isSimulatorOrUnavailable {
                            zoomButtonsRow
                                .padding(.bottom, (appState.config.position == .bottomLeft || appState.config.position == .bottomRight) ? 0 : 10)
                        }
                    }
                    .padding(.bottom, 8)
                }
                .frame(width: fittedSize.width, height: fittedSize.height)
                .clipped()
                .cornerRadius(4)
            }
            .frame(width: maxW, height: maxH)
        }
    }

    private var statusPill: some View {
        Button {
            showEditorSheet = true
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(statusDotColor)
                    .frame(width: 7, height: 7)
                Text(statusPillLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.55))
            .clipShape(Capsule())
        }
    }

    private var statusDotColor: Color {
        if appState.config.useManualTime || appState.config.useManualLocation {
            return Color(hex: appState.config.accentHex)
        }
        return locationManager.currentLocation != nil ? .green : .orange
    }

    private var statusPillLabel: String {
        if appState.config.useManualTime && appState.config.useManualLocation {
            return "Giờ & Vị trí tay"
        } else if appState.config.useManualTime {
            return "Giờ chỉnh tay"
        } else if appState.config.useManualLocation {
            return "Vị trí chỉnh tay"
        }
        return locationManager.currentLocation != nil ? "GPS trực tiếp" : "Đang dò GPS"
    }

    // MARK: - Thanh Bộ lọc màu & Bù sáng EV

    private var filterAndExposureBar: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(CameraFilter.allCases) { f in
                        let selected = appState.captureSettings.filter == f
                        Button {
                            appState.captureSettings.filter = f
                        } label: {
                            VStack(spacing: 4) {
                                Circle()
                                    .fill(Color(hex: f.previewHex))
                                    .frame(width: 24, height: 24)
                                    .overlay(
                                        Circle()
                                            .stroke(selected ? Color.white : Color.clear, lineWidth: 2)
                                    )
                                Text(f.displayName)
                                    .font(.system(size: 10, weight: selected ? .bold : .medium))
                                    .foregroundColor(selected ? Color(hex: appState.config.accentHex) : .white.opacity(0.75))
                            }
                            .frame(minWidth: 52)
                        }
                    }
                }
                .padding(.horizontal, 14)
            }

            HStack(spacing: 10) {
                Image(systemName: "sun.max.fill")
                    .font(.caption)
                    .foregroundColor(Color(hex: appState.config.accentHex))
                Slider(value: $appState.captureSettings.exposureBias, in: -2.0...2.0, step: 0.1)
                    .tint(Color(hex: appState.config.accentHex))
                    .onChange(of: appState.captureSettings.exposureBias) { val in
                        cameraService.setExposureBias(val)
                    }
                Text(String(format: "%+.1f EV", appState.captureSettings.exposureBias))
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: 48, alignment: .trailing)
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 8)
        .background(Color(white: 0.08))
    }

    // MARK: - Thanh nút tắt gọn (Ghi chú • Bản đồ • Chỉnh dấu)

    private var quickChipsBar: some View {
        HStack(spacing: 8) {
            Button {
                quickNoteDraft = appState.config.note
                showQuickNoteAlert = true
            } label: {
                Label(appState.config.note.isEmpty ? "Ghi chú" : appState.config.note, systemImage: "square.and.pencil")
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.14))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }

            Button {
                showQuickMapPicker = true
            } label: {
                Label(appState.config.useManualLocation ? "Vị trí tay" : "Chọn bản đồ", systemImage: "map.fill")
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(appState.config.useManualLocation ? Color(hex: appState.config.accentHex).opacity(0.24) : Color.white.opacity(0.14))
                    .foregroundColor(appState.config.useManualLocation ? Color(hex: appState.config.accentHex) : .white)
                    .clipShape(Capsule())
            }

            Button {
                showEditorSheet = true
            } label: {
                Label(appState.config.useManualTime ? "Giờ tay" : "Giờ & Dấu", systemImage: "clock.fill")
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(appState.config.useManualTime ? Color(hex: appState.config.accentHex).opacity(0.24) : Color.white.opacity(0.14))
                    .foregroundColor(appState.config.useManualTime ? Color(hex: appState.config.accentHex) : .white)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Color.black.opacity(0.95))
    }

    private var zoomButtonsRow: some View {
        HStack(spacing: 10) {
            if cameraService.hasUltraWide {
                zoomChip(label: "0.5x", factor: 0.5)
            }
            zoomChip(label: "1x", factor: 1.0)
            zoomChip(label: "2x", factor: 2.0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.black.opacity(0.45))
        .clipShape(Capsule())
    }

    private func zoomChip(label: String, factor: CGFloat) -> some View {
        let isActive = abs(cameraService.zoomFactor - factor) < 0.15
        return Button {
            cameraService.setDisplayZoom(factor)
        } label: {
            Text(label)
                .font(.caption.weight(.bold))
                .foregroundColor(isActive ? Color(hex: appState.config.accentHex) : .white)
                .frame(minWidth: 30, minHeight: 24)
                .background(isActive ? Color.white.opacity(0.18) : Color.clear)
                .clipShape(Capsule())
                .rotationEffect(.degrees(effectiveOrientation.uiRotationDegrees))
                .animation(.easeInOut(duration: 0.25), value: effectiveOrientation)
        }
    }

    private var cameraFallbackPlaceholder: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.12, blue: 0.2), Color(red: 0.04, green: 0.06, blue: 0.1)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(spacing: 10) {
                Image(systemName: cameraService.cameraPermissionDenied ? "camera.fill.badge.ellipsis" : "camera.viewfinder")
                    .font(.system(size: 40))
                    .foregroundColor(.white.opacity(0.75))
                Text(cameraService.cameraPermissionDenied
                     ? "Chưa cấp quyền Camera.\nHãy mở Cài đặt iPhone → NgọcTime để bật Camera."
                     : "Không khả dụng Camera trên thiết bị này.\nBạn vẫn có thể dùng chế độ Đóng dấu ảnh.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.horizontal, 24)
                if cameraService.cameraPermissionDenied {
                    Button("Mở Cài đặt") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Color(hex: appState.config.accentHex))
                    .foregroundColor(.black)
                    .clipShape(Capsule())
                }
            }
        }
    }

    // MARK: - Cụm điều khiển dưới

    private var bottomControlsArea: some View {
        VStack(spacing: 12) {
            HStack(spacing: 22) {
                ForEach(CaptureMode.allCases) { mode in
                    Button {
                        if !cameraService.isRecording {
                            appState.captureSettings.mode = mode
                        }
                    } label: {
                        Text(mode.title)
                            .font(.subheadline.weight(appState.captureSettings.mode == mode ? .bold : .medium))
                            .foregroundColor(appState.captureSettings.mode == mode ? Color(hex: appState.config.accentHex) : .white.opacity(0.65))
                    }
                }

                Button {
                    if !cameraService.isRecording {
                        showPhotoImport = true
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "photo.badge.plus")
                            .font(.caption)
                        Text("Đóng dấu ảnh")
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.white.opacity(0.88))
                }
            }
            .padding(.top, 6)

            HStack(alignment: .center) {
                // Nút mở Album NgọcTime (kèm badge số lượng ảnh/video đã lưu)
                Button {
                    showMediaPreview = true
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Group {
                            if let thumb = appState.latestThumbnail {
                                Image(uiImage: thumb)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                            } else {
                                ZStack {
                                    Color.white.opacity(0.12)
                                    Image(systemName: "photo.on.rectangle.angled")
                                        .foregroundColor(.white.opacity(0.75))
                                }
                            }
                        }
                        .frame(width: 50, height: 50)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.white.opacity(0.35), lineWidth: 1.2)
                        )

                        if !appState.albumRecords.isEmpty {
                            Text("\(appState.albumRecords.count)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color(hex: appState.config.accentHex))
                                .clipShape(Capsule())
                                .offset(x: 6, y: -6)
                        }
                    }
                }

                Spacer()

                shutterButton

                Spacer()

                HStack(spacing: 12) {
                    Button {
                        showTemplatePicker = true
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "square.grid.2x2.fill")
                                .font(.system(size: 19))
                            Text("Mẫu (14)")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(minWidth: 48, minHeight: 48)
                        .rotationEffect(.degrees(effectiveOrientation.uiRotationDegrees))
                        .animation(.easeInOut(duration: 0.25), value: effectiveOrientation)
                    }

                    Button {
                        showEditorSheet = true
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 19))
                            Text("Sửa dấu")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundColor(Color(hex: appState.config.accentHex))
                        .frame(minWidth: 48, minHeight: 48)
                        .rotationEffect(.degrees(effectiveOrientation.uiRotationDegrees))
                        .animation(.easeInOut(duration: 0.25), value: effectiveOrientation)
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 14)
        }
        .background(Color.black.opacity(0.95))
    }

    private var shutterButton: some View {
        Button {
            handleShutterTap()
        } label: {
            ZStack {
                Circle()
                    .stroke(Color.white, lineWidth: 4)
                    .frame(width: 74, height: 74)

                if appState.captureSettings.mode == .photo {
                    Circle()
                        .fill(countdownRemaining > 0 ? Color(hex: appState.config.accentHex) : Color.white)
                        .frame(width: 62, height: 62)
                } else {
                    if cameraService.isRecording {
                        RoundedRectangle(cornerRadius: 7)
                            .fill(Color.red)
                            .frame(width: 30, height: 30)
                    } else {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 60, height: 60)
                    }
                }
            }
        }
        .disabled(appState.isProcessingMedia)
    }

    // MARK: - Actions

    private func handleShutterTap() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()

        if appState.captureSettings.mode == .photo {
            if countdownRemaining > 0 {
                cancelCountdown()
                return
            }
            let delay = appState.captureSettings.timer.rawValue
            if delay > 0 {
                startCountdown(seconds: delay)
            } else {
                captureStampedPhoto()
            }
        } else {
            if cameraService.isRecording {
                cameraService.stopRecording()
            } else {
                startStampedVideoRecording()
            }
        }
    }

    private func startCountdown(seconds: Int) {
        countdownRemaining = seconds
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { timer in
            Task { @MainActor in
                countdownRemaining -= 1
                if countdownRemaining <= 0 {
                    timer.invalidate()
                    countdownTimer = nil
                    captureStampedPhoto()
                }
            }
        }
    }

    private func cancelCountdown() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        countdownRemaining = 0
    }

    private func captureStampedPhoto() {
        withAnimation(.easeOut(duration: 0.08)) { shutterFlashOpacity = 0.85 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            withAnimation(.easeIn(duration: 0.16)) { shutterFlashOpacity = 0 }
        }

        let capturedConfig = appState.config
        let captureSettings = appState.captureSettings
        let capturedTimestamp = capturedConfig.effectiveDate(now: Date())
        let isFront = (cameraService.currentPosition == .front)
        let capturedOrientation = effectiveOrientation

        cameraService.capturePhoto(
            flash: captureSettings.flash,
            videoOrientation: capturedOrientation.captureVideoOrientation
        ) { result in
            switch result {
            case .failure(let error):
                appState.showToast("Lỗi chụp ảnh: \(error.localizedDescription)")
            case .success(let rawImage):
                Task {
                    appState.isProcessingMedia = true
                    appState.processingLabel = "Đang đóng dấu ảnh..."
                    var stampData = appState.makeCurrentStampData(locationManager: locationManager, at: capturedTimestamp)
                    if capturedConfig.showMiniMap && stampData.hasValidLocation && stampData.mapSnapshot == nil {
                        stampData.mapSnapshot = await MapSnapshotService.shared.fetchSnapshot(
                            latitude: stampData.latitude,
                            longitude: stampData.longitude,
                            hybrid: capturedConfig.mapHybridStyle
                        )
                    }

                    let shouldMirror = isFront && captureSettings.mirrorFrontCamera
                    let filteredAndCropped = await Task.detached(priority: .userInitiated) {
                        let cropped = WatermarkRenderer.normalizeAndCrop(
                            rawImage,
                            aspectRatio: captureSettings.aspectRatio,
                            isLandscape: capturedOrientation.isLandscape,
                            mirrorHorizontally: shouldMirror
                        )
                        return ImageFilterService.apply(captureSettings.filter, to: cropped)
                    }.value

                    let stamped = await Task.detached(priority: .userInitiated) {
                        WatermarkRenderer.stampPhoto(filteredAndCropped, data: stampData, config: capturedConfig)
                    }.value

                    appState.savePhotoToAlbum(stamped, address: stampData.address)

                    do {
                        if captureSettings.saveOriginalCopy {
                            try? await PhotoLibraryService.savePhoto(filteredAndCropped)
                        }
                        try await PhotoLibraryService.savePhoto(stamped)
                        appState.showToast("Đã lưu vào Thư viện & Album NgọcTime")
                    } catch {
                        appState.showToast("Đã lưu vào Album NgọcTime")
                    }
                    appState.isProcessingMedia = false
                }
            }
        }
    }

    private func startStampedVideoRecording() {
        let capturedConfig = appState.config
        let capturedOrientation = effectiveOrientation
        videoRecordStartStampDate = capturedConfig.effectiveDate(now: Date())
        var initialStampData = appState.makeCurrentStampData(locationManager: locationManager, at: videoRecordStartStampDate)

        cameraService.startRecording(
            flash: appState.captureSettings.flash,
            videoOrientation: capturedOrientation.captureVideoOrientation
        ) { result in
            switch result {
            case .failure(let error):
                appState.showToast("Lỗi quay video: \(error.localizedDescription)")
            case .success(let rawVideoURL):
                Task {
                    appState.isProcessingMedia = true
                    appState.processingLabel = "Đang đóng dấu video..."
                    if capturedConfig.showMiniMap && initialStampData.hasValidLocation && initialStampData.mapSnapshot == nil {
                        initialStampData.mapSnapshot = await MapSnapshotService.shared.fetchSnapshot(
                            latitude: initialStampData.latitude,
                            longitude: initialStampData.longitude,
                            hybrid: capturedConfig.mapHybridStyle
                        )
                    }

                    do {
                        let stampedURL = try await VideoWatermarkCompositor.stampVideo(
                            inputURL: rawVideoURL,
                            startDate: videoRecordStartStampDate,
                            baseData: initialStampData,
                            config: capturedConfig
                        )
                        try? FileManager.default.removeItem(at: rawVideoURL)

                        let durationSec = await loadVideoDuration(url: stampedURL)
                        let thumb = generateVideoThumbnail(url: stampedURL) ?? UIImage()
                        appState.saveVideoToAlbum(
                            tempURL: stampedURL,
                            thumbnail: thumb,
                            durationSeconds: durationSec,
                            address: initialStampData.address
                        )
                        try await PhotoLibraryService.saveVideo(at: stampedURL)
                        appState.showToast("Đã lưu video vào Thư viện & Album NgọcTime")
                    } catch {
                        appState.showToast("Lỗi đóng dấu video: \(error.localizedDescription)")
                    }
                    appState.isProcessingMedia = false
                }
            }
        }
    }

    private func loadVideoDuration(url: URL) async -> Double {
        let asset = AVURLAsset(url: url)
        if let duration = try? await asset.load(.duration) {
            return max(0, CMTimeGetSeconds(duration))
        }
        return 0
    }

    private func generateVideoThumbnail(url: URL) -> UIImage? {
        let asset = AVURLAsset(url: url)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        if let cg = try? gen.copyCGImage(at: .zero, actualTime: nil) {
            return UIImage(cgImage: cg)
        }
        return nil
    }

    private func showFocusBox(at point: CGPoint) {
        focusIndicatorPoint = point
        focusIndicatorOpacity = 1.0
        withAnimation(.easeOut(duration: 0.9).delay(0.25)) {
            focusIndicatorOpacity = 0.0
        }
    }

    private func fitSize(maxW: CGFloat, maxH: CGFloat, aspect: CGFloat) -> CGSize {
        let widthBasedHeight = maxW / aspect
        if widthBasedHeight <= maxH {
            return CGSize(width: maxW, height: widthBasedHeight)
        }
        return CGSize(width: maxH * aspect, height: maxH)
    }
}

private struct GridLinesOverlay: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            Path { path in
                path.move(to: CGPoint(x: w / 3, y: 0))
                path.addLine(to: CGPoint(x: w / 3, y: h))
                path.move(to: CGPoint(x: w * 2 / 3, y: 0))
                path.addLine(to: CGPoint(x: w * 2 / 3, y: h))
                path.move(to: CGPoint(x: 0, y: h / 3))
                path.addLine(to: CGPoint(x: w, y: h / 3))
                path.move(to: CGPoint(x: 0, y: h * 2 / 3))
                path.addLine(to: CGPoint(x: w, y: h * 2 / 3))
            }
            .stroke(Color.white.opacity(0.26), lineWidth: 0.8)
        }
    }
}
