import SwiftUI
import PhotosUI

struct WatermarkEditorSheet: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss

    @State private var showMapPicker = false
    @State private var selectedLogoItem: PhotosPickerItem?
    @State private var manualDateDraft: Date = Date()
    @State private var manualSecondDraft: Int = 0
    @State private var latText: String = ""
    @State private var lonText: String = ""
    @State private var altText: String = ""
    @State private var newPresetLabel: String = ""
    @State private var showSavePresetAlert = false

    private let weatherPresets = ["Trời nắng", "Ít mây", "Nhiều mây", "Sương mù", "Mưa phùn", "Có mưa", "Mưa giông"]
    private let shiftPresets = ["VÀO CA", "TAN CA", "TĂNG CA", "KIỂM TRA"]

    var body: some View {
        NavigationView {
            Form {
                // 1. Thời gian
                Section {
                    Toggle("Chỉnh sửa Ngày & Giờ thủ công", isOn: $appState.config.useManualTime)
                        .tint(Color(hex: appState.config.accentHex))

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

                        Toggle("Đồng hồ tiếp tục chạy từ mốc này", isOn: $appState.config.manualTimeTicksForward)
                            .tint(Color(hex: appState.config.accentHex))

                        Button("Đặt về thời gian hiện tại") {
                            let now = Date()
                            manualDateDraft = now
                            manualSecondDraft = Calendar.current.component(.second, from: now)
                            appState.config.setManualDate(now, now: now)
                        }
                    }

                    Toggle("Hiển thị giờ", isOn: $appState.config.showTime)
                    if appState.config.showTime {
                        Toggle("Hiển thị giây (HH:mm:ss)", isOn: $appState.config.showSeconds)
                        Toggle("Định dạng 24 giờ", isOn: $appState.config.use24Hour)
                    }
                    Toggle("Hiển thị ngày", isOn: $appState.config.showDate)
                    if appState.config.showDate {
                        Toggle("Hiển thị Thứ tiếng Việt", isOn: $appState.config.showWeekday)
                    }
                } header: {
                    Text("Thời gian")
                }

                // 2. Vị trí & Bản đồ
                Section {
                    Toggle("Chỉnh sửa Vị trí thủ công", isOn: $appState.config.useManualLocation)
                        .tint(Color(hex: appState.config.accentHex))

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

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Địa chỉ hiển thị")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            TextField("Nhập địa chỉ tùy ý...", text: $appState.config.manualAddress, axis: .vertical)
                                .lineLimit(2...4)
                        }

                        HStack {
                            Text("Vĩ độ (Lat)")
                                .foregroundColor(.secondary)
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
                            Text("Kinh độ (Lon)")
                                .foregroundColor(.secondary)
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
                            Text("Độ cao (m)")
                                .foregroundColor(.secondary)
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

                        if let gps = locationManager.currentLocation {
                            Button("Lấy tọa độ & địa chỉ GPS thật hiện tại") {
                                appState.config.manualLatitude = gps.coordinate.latitude
                                appState.config.manualLongitude = gps.coordinate.longitude
                                appState.config.manualAltitude = gps.altitude
                                appState.config.manualAddress = locationManager.currentAddress
                                syncCoordFields()
                            }
                        }

                        Button("Lưu địa điểm này vào danh sách nhanh") {
                            newPresetLabel = ""
                            showSavePresetAlert = true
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
                    }

                    Toggle("Hiển thị Địa chỉ", isOn: $appState.config.showAddress)
                    Toggle("Hiển thị Tọa độ GPS", isOn: $appState.config.showCoordinates)
                    Toggle("Hiển thị Độ cao", isOn: $appState.config.showAltitude)
                    Toggle("Hiển thị Bản đồ mini", isOn: $appState.config.showMiniMap)
                    if appState.config.showMiniMap {
                        Toggle("Bản đồ kiểu Vệ tinh", isOn: $appState.config.mapHybridStyle)
                    }
                } header: {
                    Text("Vị trí & Bản đồ")
                }

                // 3. Thời tiết & La bàn (Mới v2.0)
                Section {
                    Toggle("Hiển thị Thời tiết", isOn: $appState.config.showWeather)
                    if appState.config.showWeather {
                        Toggle("Chỉnh sửa Thời tiết thủ công", isOn: $appState.config.useManualWeather)
                        if appState.config.useManualWeather {
                            Picker("Trạng thái", selection: $appState.config.manualWeatherCondition) {
                                ForEach(weatherPresets, id: \.self) { cond in
                                    Text("\(WeatherService.symbol(for: cond)) \(cond)").tag(cond)
                                }
                            }
                            VStack(alignment: .leading) {
                                Text("Nhiệt độ: \(Int(appState.config.manualTemperatureC.rounded()))°C")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Slider(value: $appState.config.manualTemperatureC, in: 0...48, step: 1)
                                    .tint(Color(hex: appState.config.accentHex))
                            }
                            Stepper("Độ ẩm: \(appState.config.manualHumidity)%", value: $appState.config.manualHumidity, in: 10...100, step: 5)
                        } else if let w = appState.currentWeather {
                            Text("Thời tiết GPS hiện tại: \(w.formattedSummary)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    Toggle("Hiển thị La bàn", isOn: $appState.config.showCompass)
                    if appState.config.showCompass {
                        Toggle("Chỉnh hướng La bàn thủ công", isOn: $appState.config.useManualHeading)
                        if appState.config.useManualHeading {
                            VStack(alignment: .leading) {
                                Text("Hướng: \(String(format: "%.0f° %@", appState.config.manualHeadingDegrees, StampData.cardinalLabel(for: appState.config.manualHeadingDegrees)))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Slider(value: $appState.config.manualHeadingDegrees, in: 0...359, step: 1)
                                    .tint(Color(hex: appState.config.accentHex))
                            }
                        }
                    }
                } header: {
                    Text("Thời tiết & La bàn")
                }

                // 4. Thông tin, Ca làm, Tem kiểm định & Logo
                Section {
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

                    Toggle("Hiển thị Tên dự án / Công trình", isOn: $appState.config.showProjectName)
                    if appState.config.showProjectName {
                        TextField("Ví dụ: Công trình A1 / Đơn giao hàng", text: $appState.config.projectName)
                    }

                    Toggle("Hiển thị Tên người chụp", isOn: $appState.config.showPersonName)
                    if appState.config.showPersonName {
                        TextField("Ví dụ: Nguyễn Ngọc", text: $appState.config.personName)
                    }

                    Toggle("Hiển thị Ghi chú", isOn: $appState.config.showNote)
                    if appState.config.showNote {
                        TextField("Nhập ghi chú thêm...", text: $appState.config.note, axis: .vertical)
                            .lineLimit(1...3)
                    }

                    Toggle("Hiển thị Huy hiệu xác thực", isOn: $appState.config.showVerifiedBadge)
                    if appState.config.showVerifiedBadge {
                        TextField("NgọcTime • Đã xác thực", text: $appState.config.customBadgeText)
                    }

                    Toggle("Hiển thị Logo NgọcTime mặc định", isOn: $appState.config.useBuiltInBrandLogo)
                        .tint(Color(hex: appState.config.accentHex))

                    HStack {
                        let hasCustomLogo = appState.config.customLogoData != nil
                        PhotosPicker(selection: $selectedLogoItem, matching: .images) {
                            Label(hasCustomLogo ? "Đổi Logo tùy chỉnh" : "Chọn Logo tùy chỉnh", systemImage: "photo.circle")
                        }
                        Spacer()
                        if let logoData = appState.config.customLogoData, let logo = UIImage(data: logoData) {
                            Image(uiImage: logo)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 30, height: 30)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                            Button(role: .destructive) {
                                appState.config.customLogoData = nil
                            } label: {
                                Image(systemName: "trash")
                            }
                        } else if appState.config.useBuiltInBrandLogo {
                            Image("BrandLogo")
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 30, height: 30)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                } header: {
                    Text("Thông tin, Ca làm & Logo")
                }
            }
            .navigationTitle("Chỉnh sửa dấu NgọcTime")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .onAppear {
                let effective = appState.config.effectiveDate(now: Date())
                manualDateDraft = effective
                manualSecondDraft = Calendar.current.component(.second, from: effective)
                syncCoordFields()
            }
            .onChange(of: selectedLogoItem) { item in
                guard let item = item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let uiImg = UIImage(data: data),
                       let jpeg = uiImg.jpegData(compressionQuality: 0.8) {
                        appState.config.customLogoData = jpeg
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
            .alert("Lưu địa điểm nhanh", isPresented: $showSavePresetAlert) {
                TextField("Tên gợi nhớ (vd: Kho hàng A)", text: $newPresetLabel)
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
