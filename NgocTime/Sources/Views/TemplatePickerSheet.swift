import SwiftUI

struct TemplatePickerSheet: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss

    @State private var selectedCategory: WatermarkCategory = .all

    private var filteredTemplates: [WatermarkTemplate] {
        if selectedCategory == .all {
            return WatermarkTemplate.allCases
        }
        return WatermarkTemplate.allCases.filter { $0.category == selectedCategory }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Xem trước trực tiếp thẻ dấu + tem kiểm định
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Xem trước mẫu dấu")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)

                        let sample = appState.makeCurrentStampData(locationManager: locationManager)
                        let previewCard = WatermarkRenderer.renderWatermarkCard(
                            data: sample,
                            config: appState.config,
                            targetCardWidth: 320
                        )
                        let previewSticker = WatermarkRenderer.renderStickerStamp(
                            sticker: appState.config.sticker,
                            customText: appState.config.customStickerText,
                            date: sample.date,
                            targetSize: 78
                        )

                        ZStack(alignment: .topTrailing) {
                            LinearGradient(
                                colors: [Color(red: 0.14, green: 0.19, blue: 0.28), Color(red: 0.08, green: 0.10, blue: 0.15)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            Image(uiImage: previewCard)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxWidth: previewCard.size.width)
                                .padding(14)

                            if let sImg = previewSticker {
                                Image(uiImage: sImg)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 96)
                                    .padding(8)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .cornerRadius(14)
                    }

                    // Lọc theo 6 danh mục
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(WatermarkCategory.allCases) { cat in
                                let active = selectedCategory == cat
                                Button {
                                    selectedCategory = cat
                                } label: {
                                    Text(cat.displayName)
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(active ? Color(hex: appState.config.accentHex) : Color(UIColor.secondarySystemGroupedBackground))
                                        .foregroundColor(active ? .black : .primary)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }

                    // Danh sách 10 mẫu dấu
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Mẫu giao diện (\(filteredTemplates.count))")
                            .font(.headline)

                        ForEach(filteredTemplates) { tpl in
                            let selected = appState.config.template == tpl
                            Button {
                                appState.config.template = tpl
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: tpl.iconName)
                                        .font(.title2)
                                        .foregroundColor(selected ? Color(hex: appState.config.accentHex) : .secondary)
                                        .frame(width: 36)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(tpl.displayName)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundColor(.primary)
                                        Text(tpl.shortDescription)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer()
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(Color(hex: appState.config.accentHex))
                                    }
                                }
                                .padding(12)
                                .background(Color(UIColor.secondarySystemGroupedBackground))
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(selected ? Color(hex: appState.config.accentHex) : Color.clear, lineWidth: 1.8)
                                )
                            }
                        }
                    }

                    // Tem / Con dấu kiểm định
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Tem / Con dấu kiểm định")
                            .font(.headline)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(StampSticker.allCases) { st in
                                    let active = appState.config.sticker == st
                                    Button {
                                        appState.config.sticker = st
                                    } label: {
                                        VStack(spacing: 5) {
                                            Image(systemName: st.iconName)
                                                .font(.title3)
                                                .foregroundColor(active ? Color(hex: st.colorHex) : .secondary)
                                            Text(st.displayName)
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundColor(.primary)
                                        }
                                        .frame(minWidth: 74, minHeight: 54)
                                        .padding(.horizontal, 6)
                                        .background(Color(UIColor.secondarySystemGroupedBackground))
                                        .cornerRadius(10)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(active ? Color(hex: st.colorHex) : Color.clear, lineWidth: 1.8)
                                        )
                                    }
                                }
                            }
                        }

                        if appState.config.sticker == .custom {
                            TextField("Nhập chữ trên con dấu...", text: $appState.config.customStickerText)
                                .textFieldStyle(.roundedBorder)
                        }
                    }

                    // Bảng màu nhấn (7 màu)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Màu nhấn")
                            .font(.headline)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(AccentColorPreset.presets) { preset in
                                    let isChosen = appState.config.accentHex.uppercased() == preset.hex.uppercased()
                                    Button {
                                        appState.config.accentHex = preset.hex
                                    } label: {
                                        VStack(spacing: 5) {
                                            Circle()
                                                .fill(Color(hex: preset.hex))
                                                .frame(width: 34, height: 34)
                                                .overlay(
                                                    Circle()
                                                        .stroke(isChosen ? Color.white : Color.clear, lineWidth: 2.5)
                                                )
                                            Text(preset.name)
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Vị trí 4 góc
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Vị trí đặt dấu trên ảnh")
                            .font(.headline)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(WatermarkPosition.allCases) { pos in
                                let selected = appState.config.position == pos
                                Button {
                                    appState.config.position = pos
                                } label: {
                                    Text(pos.displayName)
                                        .font(.subheadline.weight(.medium))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(selected ? Color(hex: appState.config.accentHex).opacity(0.22) : Color(UIColor.secondarySystemGroupedBackground))
                                        .foregroundColor(selected ? Color(hex: appState.config.accentHex) : .primary)
                                        .cornerRadius(10)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(selected ? Color(hex: appState.config.accentHex) : Color.clear, lineWidth: 1.5)
                                        )
                                }
                            }
                        }
                    }

                    // Kích thước & Độ mờ nền
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Kích thước dấu")
                                    .font(.subheadline.weight(.semibold))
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
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("\(Int(appState.config.backgroundOpacity * 100))%")
                                    .font(.caption.monospacedDigit())
                                    .foregroundColor(.secondary)
                            }
                            Slider(value: $appState.config.backgroundOpacity, in: 0.0...0.85, step: 0.05)
                                .tint(Color(hex: appState.config.accentHex))
                        }
                    }
                    .padding(14)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .cornerRadius(12)
                }
                .padding()
            }
            .background(Color(UIColor.systemGroupedBackground))
            .navigationTitle("Bộ mẫu NgọcTime (14)")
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
