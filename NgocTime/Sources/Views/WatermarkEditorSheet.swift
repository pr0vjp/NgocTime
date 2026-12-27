import SwiftUI
import PhotosUI

/// Bảng chỉnh sửa dấu NgọcTime gọn gàng: Live Preview cố định trên cùng + 3 Tab (Cơ bản • Hiển thị • Bố cục).
struct WatermarkEditorSheet: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss

    enum EditorTab: String, CaseIterable, Identifiable {
        case basic = "Cơ bản"
        case display = "Hiển thị"
        case layout = "Bố cục"
        var id: String { rawValue }
    }

    @State private var activeTab: EditorTab = .basic
    @State private var showMapPicker = false
    @State private var selectedLogoItem: PhotosPickerItem?
    @State private var manualDateDraft: Date = Date()
    @State private var manualSecondDraft: Int = 0
    @State private var latText: String = ""
    @State private var lonText: String = ""
    @State private var altText: String = ""
    @State private var newPresetLabel: String = ""
    @State private var showSavePresetAlert = false
    @State private var showAdvancedOptions = false
    @State private var previewSnapshotDate: Date = Date()

    private let weatherPresets = ["Trời nắng", "Ít mây", "Nhiều mây", "Sương mù", "Mưa phùn", "Có mưa", "Mưa giông"]
    private let shiftPresets = ["VÀO CA", "TAN CA", "TĂNG CA", "KIỂM TRA"]

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Live Preview cố định ở trên cùng để thấy ngay kết quả khi chỉnh
                livePreviewBanner

                // Thanh chọn 3 tab gọn sạch
                Picker("Mục chỉnh sửa", selection: $activeTab) {
                    ForEach(EditorTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)

                // Nội dung theo tab
                Form {
                    switch activeTab {
                    case .basic:
                        basicTabContent
                    case .display:
                        displayTabContent
                    case .layout:
                        layoutTabContent
                    }
                }
            }
            .navigationTitle("Chỉnh sửa dấu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .onAppear {
                let now = Date()
                previewSnapshotDate = now
                let effective = appState.config.effectiveDate(now: now)
                manualDateDraft = effective
                manualSecondDraft = Calendar.current.component(.second, from: effective)
                syncCoordFields()
            }
            .onChange(of: selectedLogoItem) { item in
                guard let item = item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        if appState.setCustomLogo(from: data) {
                            appState.showToast("Đã cập nhật Logo PNG giữ nguyên nền")
                        }
                    }
                }
            }
            .sheet(isPresented: $showMapPicker) {
                MapLocationPickerView(
                    initialLatitude: appState.config.manualLatitude,
                    initialLongitude: appState.config.manualLongitude,
                    initialAddress: appState.config.manualAddress
                ) { lat, lon, address in
                    appState.config.useManualLocation = true
                    appState.config.manualLatitude = lat
                    appState.config.manualLongitude = lon
                    appState.config.manualAddress = address
                    syncCoordFields()
                }
            }
            .alert("Lưu địa điểm hay dùng", isPresented: $showSavePresetAlert) {
                TextField("Tên gợi nhớ (vd: Công trình A)", text: $newPresetLabel)
                Button("Lưu") {
                    let cleanLabel = newPresetLabel.trimmingCharacters(in: .whitespacesAndNewlines)
                    let item = SavedLocationPreset(
                        label: cleanLabel.isEmpty ? appState.config.manualAddress : cleanLabel,
                        address: appState.config.manualAddress,
                        latitude: appState.config.manualLatitude,
                        longitude: appState.config.manualLongitude,
                        altitude: appState.config.manualAltitude
                    )
                    appState.config.savedLocations.insert(item, at: 0)
                }
                Button("Hủy", role: .cancel) {}
            }
        }
    }

    // MARK: - Live Preview

    private var livePreviewBanner: some View {
        let sample = appState.makeCurrentStampData(locationManager: locationManager, now: previewSnapshotDate)
        let cardImg = WatermarkRenderer.renderWatermarkCard(
            data: sample,
            config: appState.config,
            targetCardWidth: 320
        )
        return ZStack {
            LinearGradient(
                colors: [Color(red: 0.12, green: 0.17, blue: 0.25), Color(red: 0.06, green: 0.08, blue: 0.13)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(uiImage: cardImg)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: cardImg.size.width, maxHeight: 132)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 152)
    }

    // MARK: - Tab 1: Cơ bản (Thời gian • Vị trí • Nội dung)

    @ViewBuilder
    private var basicTabContent: some View {
        Section("Thời gian") {
            Picker("Nguồn thời gian", selection: $appState.config.useManualTime) {
                Text("Giờ thực tế").tag(false)
                Text("Chỉnh tay").tag(true)
            }
            .pickerStyle(.segmented)

            if appState.config.useManualTime {
                DatePicker(
                    "Ngày & Giờ",
                    selection: $manualDateDraft,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .environment(\.locale, Locale(identifier: "vi_VN"))
                .onChange(of: manualDateDraft) { _ in
                    applyDraftDateToConfig()
                }

                Stepper("Giây: \(String(format: "%02d", manualSecondDraft))", value: $manualSecondDraft, in: 0...59)
                    .onChange(of: manualSecondDraft) { _ in
                        applyDraftDateToConfig()
                    }

                Button("Đặt về thời gian hiện tại") {
                    let now = Date()
                    manualDateDraft = now
                    manualSecondDraft = Calendar.current.component(.second, from: now)
                    appState.config.setManualDate(now, now: now)
                }
            }
        }

        Section("Vị trí") {
            Picker("Nguồn vị trí", selection: $appState.config.useManualLocation) {
                Text("GPS thực tế").tag(false)
                Text("Chỉnh tay").tag(true)
            }
            .pickerStyle(.segmented)

            if appState.config.useManualLocation {
                Button {
                    showMapPicker = true
                } label: {
                    HStack {
                        Image(systemName: "map.fill")
                        Text("Chọn vị trí trên Bản đồ")
                            .fontWeight(.semibold)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .foregroundColor(Color(hex: appState.config.accentHex))
                }

                TextField("Nhập địa chỉ hiển thị...", text: $appState.config.manualAddress, axis: .vertical)
                    .lineLimit(2...3)

                HStack {
                    if let gps = locationManager.currentLocation {
                        Button("Lấy GPS thật") {
                            appState.config.manualLatitude = gps.coordinate.latitude
                            appState.config.manualLongitude = gps.coordinate.longitude
                            appState.config.manualAltitude = gps.altitude
                            appState.config.manualAddress = locationManager.currentAddress
                            syncCoordFields()
                        }
                        .font(.caption.weight(.semibold))
                    }
                    Spacer()
                    Button("Lưu địa điểm") {
                        newPresetLabel = ""
                        showSavePresetAlert = true
                    }
                    .font(.caption.weight(.semibold))
                }

                if !appState.config.savedLocations.isEmpty {
                    Menu("Chọn nhanh địa điểm đã lưu") {
                        ForEach(appState.config.savedLocations) { preset in
                            Button(preset.label) {
                                appState.config.manualAddress = preset.address
                                appState.config.manualLatitude = preset.latitude
                                appState.config.manualLongitude = preset.longitude
                                appState.config.manualAltitude = preset.altitude
                                syncCoordFields()
                            }
                        }
                    }
                }
            } else {
                Text("📍 \(locationManager.currentAddress)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }

        Section("Nội dung trên ảnh") {
            TextField("Ghi chú (vd: Kiểm tra hạng mục...)", text: $appState.config.note, axis: .vertical)
                .lineLimit(1...3)
            TextField("Tên dự án / Công việc", text: $appState.config.projectName)
            TextField("Tên người chụp", text: $appState.config.personName)
        }
    }

    // MARK: - Tab 2: Hiển thị (Bật/Tắt gọn gàng + Nâng cao thu gọn)

    @ViewBuilder
    private var displayTabContent: some View {
        Section {
            Button {
                appState.config.applyCleanPreset()
                appState.showToast("Đã bật chế độ dấu gọn đẹp")
            } label: {
                HStack {
                    Image(systemName: "sparkles")
                    Text("Chế độ gọn đẹp (Khuyên dùng)")
                        .fontWeight(.semibold)
                    Spacer()
                    Text("1 chạm")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .foregroundColor(Color(hex: appState.config.accentHex))
            }
        }

        Section("Thông tin chính") {
            Toggle("Hiển thị Giờ", isOn: $appState.config.showTime)
            if appState.config.showTime {
                Toggle("Hiển thị Giây (HH:mm:ss)", isOn: $appState.config.showSeconds)
            }
            Toggle("Hiển thị Ngày & Thứ", isOn: $appState.config.showDate)
            Toggle("Hiển thị Địa chỉ", isOn: $appState.config.showAddress)
            Toggle("Hiển thị Bản đồ mini", isOn: $appState.config.showMiniMap)
            if appState.config.showMiniMap {
                Toggle("Bản đồ kiểu Vệ tinh", isOn: $appState.config.mapHybridStyle)
            }
            Toggle("Hiển thị Tọa độ GPS", isOn: $appState.config.showCoordinates)
            Toggle("Hiển thị Thời tiết", isOn: $appState.config.showWeather)
        }

        Section("Logo trên ảnh & dấu") {
            Picker("Nguồn Logo", selection: $appState.config.logoMode) {
                ForEach(LogoMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            if appState.config.logoMode != .off {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(white: 0.14))
                            .frame(width: 64, height: 64)
                        if let logoImg = appState.customLogoImage {
                            Image(uiImage: logoImg)
                                .resizable()
                                .aspectRatio(contentMode: appState.config.logoShape == .original ? .fit : .fill)
                                .frame(width: 56, height: 56)
                                .clipShape(RoundedRectangle(cornerRadius: appState.config.logoShape == .circle ? 28 : (appState.config.logoShape == .rounded ? 11 : 0)))
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        let accentHex = appState.config.accentHex
                        PhotosPicker(selection: $selectedLogoItem, matching: .images) {
                            Label(appState.config.customLogoData == nil ? "Nhập Logo từ Thư viện" : "Đổi ảnh Logo khác", systemImage: "photo.badge.plus")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color(hex: accentHex))
                                .foregroundColor(.black)
                                .clipShape(Capsule())
                        }
                        Text("Hỗ trợ PNG nền trong suốt, tự tối ưu độ nét.")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }

                    Spacer(minLength: 0)

                    if appState.config.customLogoData != nil {
                        Button(role: .destructive) {
                            appState.config.customLogoData = nil
                            if appState.config.logoMode == .custom {
                                appState.config.logoMode = .builtIn
                            }
                        } label: {
                            Image(systemName: "trash")
                        }
                    }
                }
                .padding(.vertical, 4)

                Picker("Hình dạng", selection: $appState.config.logoShape) {
                    ForEach(LogoShape.allCases) { shape in
                        Text(shape.displayName).tag(shape)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Vị trí Logo", selection: $appState.config.logoPlacement) {
                    ForEach(LogoPlacement.allCases) { place in
                        Text(place.displayName).tag(place)
                    }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Kích thước Logo")
                        Spacer()
                        Text("\(Int(appState.config.logoScale * 100))%")
                            .font(.caption.monospacedDigit())
                            .foregroundColor(.secondary)
                    }
                    Slider(value: $appState.config.logoScale, in: 0.7...1.6, step: 0.05)
                        .tint(Color(hex: appState.config.accentHex))
                }
            }
        }

        Section {
            DisclosureGroup("Tùy chọn nâng cao (La bàn, Tem, Ca làm...)", isExpanded: $showAdvancedOptions) {
                Toggle("Định dạng 24 giờ", isOn: $appState.config.use24Hour)
                Toggle("Hiển thị Thứ tiếng Việt", isOn: $appState.config.showWeekday)
                if appState.config.useManualTime {
                    Toggle("Giờ chỉnh tay tự chạy tiếp", isOn: $appState.config.manualTimeTicksForward)
                }
                Toggle("Hiển thị Độ cao", isOn: $appState.config.showAltitude)
                Toggle("Hiển thị La bàn", isOn: $appState.config.showCompass)
                if appState.config.showCompass {
                    Toggle("Chỉnh hướng La bàn thủ công", isOn: $appState.config.useManualHeading)
                    if appState.config.useManualHeading {
                        Slider(value: $appState.config.manualHeadingDegrees, in: 0...359, step: 1)
                            .tint(Color(hex: appState.config.accentHex))
                    }
                }

                if appState.config.showWeather {
                    Toggle("Chỉnh Thời tiết thủ công", isOn: $appState.config.useManualWeather)
                    if appState.config.useManualWeather {
                        Picker("Trạng thái", selection: $appState.config.manualWeatherCondition) {
                            ForEach(weatherPresets, id: \.self) { cond in
                                Text("\(WeatherService.symbol(for: cond)) \(cond)").tag(cond)
                            }
                        }
                        Stepper("Nhiệt độ: \(Int(appState.config.manualTemperatureC.rounded()))°C", value: $appState.config.manualTemperatureC, in: 0...48, step: 1)
                        Stepper("Độ ẩm: \(appState.config.manualHumidity)%", value: $appState.config.manualHumidity, in: 10...100, step: 5)
                    }
                }

                Picker("Nhãn ca chấm công", selection: $appState.config.attendanceShiftLabel) {
                    ForEach(shiftPresets, id: \.self) { shift in
                        Text(shift).tag(shift)
                    }
                }

                Picker("Tem / Con dấu kiểm định", selection: $appState.config.sticker) {
                    ForEach(StampSticker.allCases) { st in
                        Text(st.displayName).tag(st)
                    }
                }
                if appState.config.sticker == .custom {
                    TextField("Nhập chữ trên tem...", text: $appState.config.customStickerText)
                }

                Toggle("Hiển thị Huy hiệu xác thực", isOn: $appState.config.showVerifiedBadge)
                if appState.config.showVerifiedBadge {
                    TextField("NgọcTime • Đã xác thực", text: $appState.config.customBadgeText)
                }

                if appState.config.useManualLocation {
                    HStack {
                        Text("Vĩ độ (Lat)").foregroundColor(.secondary)
                        Spacer()
                        TextField("10.776889", text: $latText)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                            .onChange(of: latText) { val in
                                if let d = Double(val.replacingOccurrences(of: ",", with: ".")) {
                                    appState.config.manualLatitude = d
                                }
                            }
                    }
                    HStack {
                        Text("Kinh độ (Lon)").foregroundColor(.secondary)
                        Spacer()
                        TextField("106.700806", text: $lonText)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                            .onChange(of: lonText) { val in
                                if let d = Double(val.replacingOccurrences(of: ",", with: ".")) {
                                    appState.config.manualLongitude = d
                                }
                            }
                    }
                    HStack {
                        Text("Độ cao (m)").foregroundColor(.secondary)
                        Spacer()
                        TextField("12", text: $altText)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                            .onChange(of: altText) { val in
                                if let d = Double(val.replacingOccurrences(of: ",", with: ".")) {
                                    appState.config.manualAltitude = d
                                }
                            }
                    }
                }
            }
        }
    }

    // MARK: - Tab 3: Bố cục (Vị trí 4 góc • Màu nhấn • Kích thước • Độ đậm nền)

    @ViewBuilder
    private var layoutTabContent: some View {
        Section("Vị trí đặt dấu") {
            Picker("Góc đặt", selection: $appState.config.position) {
                ForEach(WatermarkPosition.allCases) { pos in
                    Text(pos.displayName).tag(pos)
                }
            }
            .pickerStyle(.segmented)
        }

        Section("Màu nhấn") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(AccentColorPreset.presets) { preset in
                        let isChosen = appState.config.accentHex.uppercased() == preset.hex.uppercased()
                        Button {
                            appState.config.accentHex = preset.hex
                        } label: {
                            VStack(spacing: 4) {
                                Circle()
                                    .fill(Color(hex: preset.hex))
                                    .frame(width: 30, height: 30)
                                    .overlay(Circle().stroke(isChosen ? Color.white : Color.clear, lineWidth: 2.5))
                                Text(preset.name)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }

        Section("Kích thước & Độ đậm nền") {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Kích thước dấu")
                    Spacer()
                    Text("\(Int(appState.config.scale * 100))%")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }
                Slider(value: $appState.config.scale, in: 0.7...1.35, step: 0.05)
                    .tint(Color(hex: appState.config.accentHex))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Độ đậm nền khung")
                    Spacer()
                    Text("\(Int(appState.config.backgroundOpacity * 100))%")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }
                Slider(value: $appState.config.backgroundOpacity, in: 0.0...0.85, step: 0.05)
                    .tint(Color(hex: appState.config.accentHex))
            }
        }
    }

    private func syncCoordFields() {
        latText = String(format: "%.6f", appState.config.manualLatitude)
        lonText = String(format: "%.6f", appState.config.manualLongitude)
        altText = String(format: "%.0f", appState.config.manualAltitude)
    }

    private func applyDraftDateToConfig() {
        var comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: manualDateDraft)
        comps.second = manualSecondDraft
        if let combined = Calendar.current.date(from: comps) {
            appState.config.setManualDate(combined, now: Date())
        }
    }
}
