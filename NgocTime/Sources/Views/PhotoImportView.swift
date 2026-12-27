import SwiftUI
import PhotosUI

/// Màn hình đóng dấu ảnh có sẵn thông minh: hỗ trợ chọn 1 hoặc nhiều ảnh, chỉnh độc lập không ảnh hưởng Camera chính.
struct PhotoImportView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss

    struct ImportedPhotoItem: Identifiable {
        let id = UUID()
        let image: UIImage
        let exif: ExtractedExifMetadata
    }

    @State private var selectedPickerItems: [PhotosPickerItem] = []
    @State private var photos: [ImportedPhotoItem] = []
    @State private var currentIndex: Int = 0

    // Cấu hình cục bộ chỉ dùng cho phiên đóng dấu ảnh này (không làm sai lệch giờ/GPS của Camera chính)
    @State private var localConfig: WatermarkConfig = WatermarkConfig()
    @State private var localDate: Date = Date()
    @State private var localAddress: String = ""
    @State private var localLat: Double = 0
    @State private var localLon: Double = 0
    @State private var localAlt: Double = 0
    @State private var hasLocalLocation: Bool = false
    @State private var localMapSnapshot: UIImage?

    @State private var showDatePickerSheet = false
    @State private var showMapPicker = false
    @State private var showTemplatePicker = false
    @State private var isSaving = false
    @State private var saveProgressText: String = ""
    @State private var shareImages: [UIImage] = []
    @State private var showShareSheet = false
    @State private var statusMessage: String?

    private var currentPhoto: ImportedPhotoItem? {
        guard !photos.isEmpty else { return nil }
        return photos[min(currentIndex, photos.count - 1)]
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 10) {
                if let item = currentPhoto {
                    // 1. Khung xem trước ảnh lớn rõ nét
                    previewCanvas(for: item)

                    // 2. Dải thumbnail khi chọn nhiều ảnh
                    if photos.count > 1 {
                        multiPhotoStrip
                    }

                    // 3. Gợi ý thông minh áp dụng EXIF gốc nếu ảnh có
                    if item.exif.date != nil || item.exif.coordinate != nil {
                        Button {
                            applyExif(item.exif)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                Text("Dùng ngày giờ & GPS gốc của ảnh này")
                                    .font(.caption.weight(.bold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color(hex: localConfig.accentHex).opacity(0.18))
                            .foregroundColor(Color(hex: localConfig.accentHex))
                            .cornerRadius(10)
                        }
                        .padding(.horizontal, 14)
                    }

                    // 4. Bảng chỉnh nhanh 3 công năng cốt lõi: Thời gian • Địa điểm • Ghi chú & Bố cục
                    smartQuickEditorCard

                    if let msg = statusMessage {
                        Text(msg)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.green)
                    }

                    // 5. Nút Lưu / Chia sẻ
                    actionButtonsRow
                } else {
                    emptyPickerState
                }
            }
            .navigationTitle("Đóng dấu ảnh")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Đóng") { dismiss() }
                }
                if !photos.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        PhotosPicker(selection: $selectedPickerItems, maxSelectionCount: 20, matching: .images) {
                            Text("Chọn lại")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                }
            }
            .onAppear {
                syncInitialLocalState()
            }
            .onChange(of: selectedPickerItems) { items in
                guard !items.isEmpty else { return }
                loadPickedPhotos(items)
            }
            .sheet(isPresented: $showDatePickerSheet) {
                quickDateSheet
            }
            .sheet(isPresented: $showMapPicker) {
                MapLocationPickerView(
                    initialLatitude: hasLocalLocation ? localLat : 10.776889,
                    initialLongitude: hasLocalLocation ? localLon : 106.700806,
                    initialAddress: localAddress
                ) { lat, lon, addr in
                    localLat = lat
                    localLon = lon
                    localAddress = addr
                    hasLocalLocation = true
                    refreshLocalMap()
                }
            }
            .sheet(isPresented: $showTemplatePicker) {
                ImportTemplateMiniSheet(config: $localConfig, sampleData: makeLocalStampData())
            }
            .sheet(isPresented: $showShareSheet) {
                ActivityShareView(items: shareImages)
            }
        }
    }

    // MARK: - Subviews

    private func previewCanvas(for item: ImportedPhotoItem) -> some View {
        GeometryReader { geo in
            let stampData = makeLocalStampData()
            let fitted = fitSize(
                maxW: geo.size.width,
                maxH: geo.size.height,
                aspect: max(0.2, item.image.size.width / max(1, item.image.size.height))
            )
            ZStack {
                Image(uiImage: item.image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: fitted.width, height: fitted.height)

                WatermarkOverlayView(
                    data: stampData,
                    config: localConfig,
                    containerSize: fitted,
                    orientation: .portrait
                ) {
                    showDatePickerSheet = true
                }
                .frame(width: fitted.width, height: fitted.height)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .padding(.horizontal, 8)
    }

    private var multiPhotoStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(photos.enumerated()), id: \.element.id) { idx, item in
                    let isSelected = idx == currentIndex
                    Button {
                        currentIndex = idx
                    } label: {
                        Image(uiImage: item.image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(isSelected ? Color(hex: localConfig.accentHex) : Color.clear, lineWidth: 2.2)
                            )
                    }
                }
            }
            .padding(.horizontal, 14)
        }
    }

    private var smartQuickEditorCard: some View {
        VStack(spacing: 10) {
            // Dòng 1: Thời gian + Địa điểm (Bản đồ)
            HStack(spacing: 8) {
                Button {
                    showDatePickerSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "clock.fill")
                            .foregroundColor(Color(hex: localConfig.accentHex))
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Ngày & Giờ")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.secondary)
                            Text("\(DateFormatters.formattedTime(localDate, showSeconds: false, use24Hour: true)) • \(DateFormatters.formattedDate(localDate, includeWeekday: false))")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .cornerRadius(10)
                }

                Button {
                    showMapPicker = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "map.fill")
                        Text("Bản đồ")
                            .font(.caption.weight(.bold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
                    .background(Color(hex: localConfig.accentHex).opacity(0.2))
                    .foregroundColor(Color(hex: localConfig.accentHex))
                    .cornerRadius(10)
                }
            }

            // Dòng 2: Sửa trực tiếp Địa chỉ & Ghi chú
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.caption)
                    .foregroundColor(.secondary)
                TextField("Nhập địa chỉ hiển thị trên ảnh...", text: $localAddress)
                    .font(.caption)
                if !localAddress.isEmpty {
                    Button {
                        localAddress = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(UIColor.secondarySystemGroupedBackground))
            .cornerRadius(10)

            HStack(spacing: 8) {
                Image(systemName: "square.and.pencil")
                    .font(.caption)
                    .foregroundColor(.secondary)
                TextField("Ghi chú (tùy chọn)...", text: $localConfig.note)
                    .font(.caption)
                    .onChange(of: localConfig.note) { val in
                        localConfig.showNote = !val.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(UIColor.secondarySystemGroupedBackground))
            .cornerRadius(10)

            // Dòng 3: Chọn Mẫu + 4 góc đặt dấu + Kích thước
            HStack(spacing: 8) {
                Button {
                    showTemplatePicker = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.grid.2x2.fill")
                        Text(localConfig.template.displayName)
                            .lineLimit(1)
                    }
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .foregroundColor(.primary)
                    .cornerRadius(9)
                }

                Spacer(minLength: 0)

                // 4 nút góc trực quan
                HStack(spacing: 4) {
                    cornerChip(.bottomLeft, symbol: "arrow.down.left")
                    cornerChip(.bottomRight, symbol: "arrow.down.right")
                    cornerChip(.topLeft, symbol: "arrow.up.left")
                    cornerChip(.topRight, symbol: "arrow.up.right")
                }

                // Nút cỡ dấu gọn (Nhỏ / Vừa / Lớn)
                Button {
                    if localConfig.scale < 0.9 {
                        localConfig.scale = 1.0
                    } else if localConfig.scale < 1.15 {
                        localConfig.scale = 1.2
                    } else {
                        localConfig.scale = 0.8
                    }
                } label: {
                    Text("\(Int(localConfig.scale * 100))%")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                        .background(Color(UIColor.secondarySystemGroupedBackground))
                        .foregroundColor(Color(hex: localConfig.accentHex))
                        .cornerRadius(9)
                }
            }
        }
        .padding(.horizontal, 14)
    }

    private func cornerChip(_ pos: WatermarkPosition, symbol: String) -> some View {
        let active = localConfig.position == pos
        return Button {
            localConfig.position = pos
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .frame(width: 28, height: 28)
                .background(active ? Color(hex: localConfig.accentHex) : Color(UIColor.secondarySystemGroupedBackground))
                .foregroundColor(active ? .black : .primary)
                .cornerRadius(7)
        }
    }

    private var actionButtonsRow: some View {
        HStack(spacing: 10) {
            Button {
                exportAll(shareAfter: false)
            } label: {
                HStack(spacing: 8) {
                    if isSaving {
                        ProgressView().tint(.black)
                        Text(saveProgressText.isEmpty ? "Đang lưu..." : saveProgressText)
                            .fontWeight(.bold)
                    } else {
                        Image(systemName: "checkmark.circle.fill")
                        Text(photos.count > 1 ? "Lưu tất cả (\(photos.count) ảnh)" : "Lưu ảnh đã đóng dấu")
                            .fontWeight(.bold)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(Color(hex: localConfig.accentHex))
                .foregroundColor(.black)
                .cornerRadius(12)
            }
            .disabled(isSaving)

            Button {
                exportAll(shareAfter: true)
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.headline)
                    .frame(width: 50, height: 48)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .cornerRadius(12)
            }
            .disabled(isSaving)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }

    private var emptyPickerState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 56))
                .foregroundColor(Color(hex: appState.config.accentHex))
            Text("Đóng dấu ảnh có sẵn")
                .font(.title3.weight(.bold))
            Text("Chọn 1 hoặc nhiều ảnh từ Thư viện. Bạn có thể dùng ngày giờ & GPS gốc của ảnh hoặc sửa nhanh ngay dưới ảnh mà không ảnh hưởng Camera chính.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            let accentHex = appState.config.accentHex
            PhotosPicker(selection: $selectedPickerItems, maxSelectionCount: 20, matching: .images) {
                Label("Chọn ảnh từ Thư viện", systemImage: "photo.fill")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 24)
                    .padding(.vertical, 13)
                    .background(Color(hex: accentHex))
                    .foregroundColor(.black)
                    .clipShape(Capsule())
            }
            Spacer()
        }
    }

    private var quickDateSheet: some View {
        NavigationView {
            VStack(spacing: 16) {
                DatePicker(
                    "Chọn ngày & giờ",
                    selection: $localDate,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.graphical)
                .environment(\.locale, Locale(identifier: "vi_VN"))
                .padding(.horizontal)

                HStack(spacing: 12) {
                    Button("Giờ hiện tại") {
                        localDate = Date()
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .cornerRadius(10)

                    if let exifDate = currentPhoto?.exif.date {
                        Button("Giờ gốc của ảnh") {
                            localDate = exifDate
                        }
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color(hex: localConfig.accentHex).opacity(0.22))
                        .foregroundColor(Color(hex: localConfig.accentHex))
                        .cornerRadius(10)
                    }
                }
                .padding(.horizontal)
                Spacer()
            }
            .navigationTitle("Chọn Ngày & Giờ cho ảnh")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") { showDatePickerSheet = false }
                        .fontWeight(.bold)
                }
            }
        }
    }

    // MARK: - Logic

    private func syncInitialLocalState() {
        localConfig = appState.config
        let current = appState.makeCurrentStampData(locationManager: locationManager)
        localDate = current.date
        localAddress = current.address
        localLat = current.latitude
        localLon = current.longitude
        localAlt = current.altitude
        hasLocalLocation = current.hasValidLocation
        localMapSnapshot = current.mapSnapshot
    }

    private func loadPickedPhotos(_ items: [PhotosPickerItem]) {
        statusMessage = nil
        Task {
            var loaded: [ImportedPhotoItem] = []
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let uiImg = UIImage(data: data) {
                    let normalized = WatermarkRenderer.normalizedUpImage(uiImg)
                    let exif = PhotoLibraryService.extractExifMetadata(from: data)
                    loaded.append(ImportedPhotoItem(image: normalized, exif: exif))
                }
            }
            if !loaded.isEmpty {
                photos = loaded
                currentIndex = 0
                // Tự động áp dụng EXIF gốc nếu ảnh đầu tiên có thông tin
                if let firstExif = loaded.first?.exif, (firstExif.date != nil || firstExif.coordinate != nil) {
                    applyExif(firstExif)
                }
            }
        }
    }

    private func applyExif(_ exif: ExtractedExifMetadata) {
        if let d = exif.date {
            localDate = d
        }
        if let coord = exif.coordinate {
            localLat = coord.latitude
            localLon = coord.longitude
            if let alt = exif.altitude { localAlt = alt }
            hasLocalLocation = true
            locationManager.reverseGeocode(coordinate: coord) { addr in
                localAddress = addr
                refreshLocalMap()
            }
        }
        statusMessage = "Đã lấy ngày giờ & vị trí gốc từ ảnh"
    }

    private func refreshLocalMap() {
        guard hasLocalLocation, localConfig.showMiniMap else { return }
        MapSnapshotService.shared.loadSnapshotIfNeeded(
            latitude: localLat,
            longitude: localLon,
            hybrid: localConfig.mapHybridStyle
        ) { img in
            if let img = img { localMapSnapshot = img }
        }
    }

    private func makeLocalStampData() -> StampData {
        StampData(
            date: localDate,
            address: localAddress,
            latitude: localLat,
            longitude: localLon,
            altitude: localAlt,
            hasValidLocation: hasLocalLocation,
            headingDegrees: localConfig.useManualHeading ? localConfig.manualHeadingDegrees : locationManager.headingDegrees,
            weatherText: appState.makeCurrentStampData(locationManager: locationManager).weatherText,
            temperatureC: appState.makeCurrentStampData(locationManager: locationManager).temperatureC,
            weatherSymbol: appState.makeCurrentStampData(locationManager: locationManager).weatherSymbol,
            mapSnapshot: localMapSnapshot,
            customLogo: appState.customLogoImage,
            verificationCode: StampData.makeVerificationCode(from: localDate, lat: localLat, lon: localLon)
        )
    }

    private func exportAll(shareAfter: Bool) {
        guard !photos.isEmpty else { return }
        isSaving = true
        statusMessage = nil
        let cfg = localConfig
        var baseData = makeLocalStampData()
        let itemsToExport = photos

        Task {
            if cfg.showMiniMap && baseData.hasValidLocation && baseData.mapSnapshot == nil {
                baseData.mapSnapshot = await MapSnapshotService.shared.fetchSnapshot(
                    latitude: baseData.latitude,
                    longitude: baseData.longitude,
                    hybrid: cfg.mapHybridStyle
                )
            }

            var exported: [UIImage] = []
            for (idx, item) in itemsToExport.enumerated() {
                saveProgressText = itemsToExport.count > 1 ? "Đang xử lý \(idx + 1)/\(itemsToExport.count)..." : "Đang lưu..."
                let stamped = await Task.detached(priority: .userInitiated) {
                    WatermarkRenderer.stampPhoto(item.image, data: baseData, config: cfg)
                }.value
                exported.append(stamped)

                if !shareAfter {
                    appState.savePhotoToAlbum(stamped, address: baseData.address)
                    try? await PhotoLibraryService.savePhoto(stamped)
                }
            }

            isSaving = false
            saveProgressText = ""
            if shareAfter {
                shareImages = exported
                showShareSheet = true
            } else {
                statusMessage = exported.count > 1
                    ? "Đã lưu thành công \(exported.count) ảnh vào Thư viện & Album!"
                    : "Đã lưu ảnh vào Thư viện & Album NgọcTime!"
            }
        }
    }

    private func fitSize(maxW: CGFloat, maxH: CGFloat, aspect: CGFloat) -> CGSize {
        let h = maxW / aspect
        if h <= maxH {
            return CGSize(width: maxW, height: h)
        }
        return CGSize(width: maxH * aspect, height: maxH)
    }
}

/// Sheet chọn nhanh mẫu dấu ngay trong màn hình Đóng dấu ảnh (dùng localConfig độc lập).
private struct ImportTemplateMiniSheet: View {
    @Binding var config: WatermarkConfig
    let sampleData: StampData
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    let previewCard = WatermarkRenderer.renderWatermarkCard(
                        data: sampleData,
                        config: config,
                        targetCardWidth: 310
                    )
                    ZStack {
                        Color(white: 0.12)
                        Image(uiImage: previewCard)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .padding(12)
                    }
                    .cornerRadius(12)

                    ForEach(WatermarkTemplate.allCases) { tpl in
                        let selected = config.template == tpl
                        Button {
                            config.template = tpl
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: tpl.iconName)
                                    .font(.title3)
                                    .foregroundColor(selected ? Color(hex: config.accentHex) : .secondary)
                                    .frame(width: 30)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tpl.displayName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(.primary)
                                    Text(tpl.shortDescription)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(2)
                                }
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(Color(hex: config.accentHex))
                                }
                            }
                            .padding(11)
                            .background(Color(UIColor.secondarySystemGroupedBackground))
                            .cornerRadius(10)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(selected ? Color(hex: config.accentHex) : Color.clear, lineWidth: 1.5)
                            )
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Chọn mẫu dấu cho ảnh")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") { dismiss() }
                        .fontWeight(.bold)
                }
            }
        }
    }
}

struct ActivityShareView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
