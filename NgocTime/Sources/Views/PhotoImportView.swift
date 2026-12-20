import SwiftUI
import PhotosUI

struct PhotoImportView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss

    @State private var selectedItem: PhotosPickerItem?
    @State private var importedImage: UIImage?
    @State private var exifMetadata: ExtractedExifMetadata?
    @State private var selectedFilter: CameraFilter = .original
    @State private var showTemplatePicker = false
    @State private var showEditor = false
    @State private var isSaving = false
    @State private var shareImage: UIImage?
    @State private var statusMessage: String?

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                if let image = importedImage {
                    GeometryReader { geo in
                        let stampData = appState.makeCurrentStampData(locationManager: locationManager)
                        let fitted = fitSize(
                            maxW: geo.size.width,
                            maxH: geo.size.height,
                            aspect: max(0.2, image.size.width / max(1, image.size.height))
                        )
                        ZStack {
                            Image(uiImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .saturation(selectedFilter.previewSaturation)
                                .contrast(selectedFilter.previewContrast)
                                .brightness(selectedFilter.previewBrightness)
                                .frame(width: fitted.width, height: fitted.height)

                            WatermarkOverlayView(
                                data: stampData,
                                config: appState.config,
                                containerSize: fitted,
                                orientation: .portrait
                            ) {
                                showEditor = true
                            }
                            .frame(width: fitted.width, height: fitted.height)
                        }
                        .frame(width: geo.size.width, height: geo.size.height)
                    }
                } else {
                    Spacer()
                    VStack(spacing: 14) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 54))
                            .foregroundColor(Color(hex: appState.config.accentHex))
                        Text("Chọn ảnh từ Thư viện để đóng dấu NgọcTime")
                            .font(.headline)
                            .multilineTextAlignment(.center)
                        Text("Hỗ trợ đọc ngày giờ và tọa độ GPS gốc (EXIF) từ ảnh có sẵn, kèm 8 bộ lọc màu.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)

                        let accentHex = appState.config.accentHex
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            Label("Chọn ảnh từ Thư viện", systemImage: "photo.fill")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                                .background(Color(hex: accentHex))
                                .foregroundColor(.black)
                                .clipShape(Capsule())
                        }
                    }
                    Spacer()
                }

                // Thanh bộ lọc màu cho ảnh Import
                if importedImage != nil {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(CameraFilter.allCases) { f in
                                let active = selectedFilter == f
                                Button {
                                    selectedFilter = f
                                } label: {
                                    Text(f.displayName)
                                        .font(.caption2.weight(active ? .bold : .medium))
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(active ? Color(hex: appState.config.accentHex) : Color(UIColor.secondarySystemGroupedBackground))
                                        .foregroundColor(active ? .black : .primary)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                }

                if let exif = exifMetadata, (exif.date != nil || exif.coordinate != nil) {
                    Button {
                        applyExif(exif)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles")
                            Text("Áp dụng ngày giờ & GPS gốc của ảnh")
                                .font(.caption.weight(.bold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Color(hex: appState.config.accentHex).opacity(0.18))
                        .foregroundColor(Color(hex: appState.config.accentHex))
                        .cornerRadius(10)
                    }
                    .padding(.horizontal)
                }

                if let msg = statusMessage {
                    Text(msg)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.green)
                }

                if importedImage != nil {
                    HStack(spacing: 10) {
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            Label("Đổi ảnh", systemImage: "photo")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color(UIColor.secondarySystemGroupedBackground))
                                .cornerRadius(10)
                        }

                        Button {
                            showTemplatePicker = true
                        } label: {
                            Label("Mẫu (10)", systemImage: "square.grid.2x2")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color(UIColor.secondarySystemGroupedBackground))
                                .cornerRadius(10)
                        }

                        Button {
                            showEditor = true
                        } label: {
                            Label("Sửa dấu", systemImage: "slider.horizontal.3")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color(UIColor.secondarySystemGroupedBackground))
                                .cornerRadius(10)
                        }
                    }
                    .padding(.horizontal)

                    HStack(spacing: 12) {
                        Button {
                            exportStamped(shareAfter: false)
                        } label: {
                            HStack {
                                if isSaving { ProgressView().tint(.black) }
                                Text("Lưu vào Thư viện & Album")
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Color(hex: appState.config.accentHex))
                            .foregroundColor(.black)
                            .cornerRadius(12)
                        }
                        .disabled(isSaving)

                        Button {
                            exportStamped(shareAfter: true)
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.headline)
                                .frame(width: 50, height: 48)
                                .background(Color(UIColor.secondarySystemGroupedBackground))
                                .cornerRadius(12)
                        }
                        .disabled(isSaving)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 12)
                }
            }
            .navigationTitle("Đóng dấu ảnh có sẵn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Đóng") { dismiss() }
                }
            }
            .onChange(of: selectedItem) { item in
                guard let item = item else { return }
                loadPickedPhoto(item)
            }
            .sheet(isPresented: $showTemplatePicker) {
                TemplatePickerSheet()
            }
            .sheet(isPresented: $showEditor) {
                WatermarkEditorSheet()
            }
            .sheet(item: Binding(
                get: { shareImage.map { ShareImageWrapper(image: $0) } },
                set: { if $0 == nil { shareImage = nil } }
            )) { wrapper in
                ActivityShareView(items: [wrapper.image])
            }
        }
    }

    private func loadPickedPhoto(_ item: PhotosPickerItem) {
        statusMessage = nil
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let uiImg = UIImage(data: data) else {
                return
            }
            importedImage = WatermarkRenderer.normalizedUpImage(uiImg)
            exifMetadata = PhotoLibraryService.extractExifMetadata(from: data)
        }
    }

    private func applyExif(_ exif: ExtractedExifMetadata) {
        if let d = exif.date {
            appState.config.useManualTime = true
            appState.config.manualTimeTicksForward = false
            appState.config.setManualDate(d, now: Date())
        }
        if let coord = exif.coordinate {
            appState.config.useManualLocation = true
            appState.config.manualLatitude = coord.latitude
            appState.config.manualLongitude = coord.longitude
            if let alt = exif.altitude {
                appState.config.manualAltitude = alt
            }
            locationManager.reverseGeocode(coordinate: coord) { addr in
                appState.config.manualAddress = addr
                appState.refreshMiniMapAndWeatherIfNeeded(locationManager: locationManager)
            }
        }
        statusMessage = "Đã áp dụng thông tin EXIF gốc của ảnh"
    }

    private func exportStamped(shareAfter: Bool) {
        guard let source = importedImage else { return }
        isSaving = true
        statusMessage = nil
        let cfg = appState.config
        let filterChoice = selectedFilter
        var data = appState.makeCurrentStampData(locationManager: locationManager)

        Task {
            if cfg.showMiniMap && data.hasValidLocation && data.mapSnapshot == nil {
                data.mapSnapshot = await MapSnapshotService.shared.fetchSnapshot(
                    latitude: data.latitude,
                    longitude: data.longitude,
                    hybrid: cfg.mapHybridStyle
                )
            }
            let result = await Task.detached(priority: .userInitiated) {
                let filtered = ImageFilterService.apply(filterChoice, to: source)
                return WatermarkRenderer.stampPhoto(filtered, data: data, config: cfg)
            }.value

            if shareAfter {
                isSaving = false
                shareImage = result
            } else {
                appState.savePhotoToAlbum(result, address: data.address)
                do {
                    try await PhotoLibraryService.savePhoto(result)
                    statusMessage = "Đã lưu vào Thư viện & Album NgọcTime!"
                } catch {
                    statusMessage = "Đã lưu vào Album NgọcTime!"
                }
                isSaving = false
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

private struct ShareImageWrapper: Identifiable {
    let id = UUID()
    let image: UIImage
}

struct ActivityShareView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
