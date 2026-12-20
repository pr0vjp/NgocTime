import SwiftUI

struct SettingsSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var showResetConfirm = false
    @State private var albumSizeText = "0 MB"

    var body: some View {
        NavigationView {
            Form {
                Section("Camera") {
                    Toggle("Tự động xoay dấu khi xoay ngang máy", isOn: $appState.captureSettings.autoRotateWatermark)
                    Toggle("Hiện lưới bố cục 3×3", isOn: $appState.captureSettings.showGrid)
                    Toggle("Lật ảnh camera trước đúng góc nhìn", isOn: $appState.captureSettings.mirrorFrontCamera)
                    Toggle("Lưu thêm 1 bản ảnh gốc không dấu", isOn: $appState.captureSettings.saveOriginalCopy)
                }

                Section("Album & Bộ nhớ nội bộ") {
                    HStack {
                        Text("Số lượng trong Album NgọcTime")
                        Spacer()
                        Text("\(appState.albumRecords.count) mục")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Dung lượng Album")
                        Spacer()
                        Text(albumSizeText)
                            .foregroundColor(.secondary)
                    }
                    Button("Dọn tệp tạm (Cache)") {
                        MediaStorageService.clearTemporaryCache()
                        appState.showToast("Đã dọn tệp tạm")
                    }
                }

                Section("Cài đặt dấu mặc định") {
                    Button(role: .destructive) {
                        showResetConfirm = true
                    } label: {
                        Label("Khôi phục cài đặt mặc định", systemImage: "arrow.counterclockwise")
                    }
                }

                Section("Thông tin ứng dụng") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("NgọcTime • Phiên bản 2.1.0 (Timemark Pro Full)")
                            .font(.subheadline.weight(.semibold))
                        Text("Hỗ trợ tự động xoay dấu ngày giờ, logo, tem, ảnh và video khi xoay ngang máy (kể cả khi bật Khóa xoay màn hình), 10 mẫu dấu, 8 bộ lọc màu, hẹn giờ chụp, thời tiết GPS trực tiếp, la bàn vector và Album nội bộ.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)

                    Button("Mở Cài đặt quyền iPhone") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
            }
            .navigationTitle("Cài đặt NgọcTime")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .onAppear {
                let bytes = MediaStorageService.albumSizeBytes()
                let mb = Double(bytes) / (1024.0 * 1024.0)
                albumSizeText = String(format: "%.2f MB", mb)
            }
            .alert("Khôi phục mặc định?", isPresented: $showResetConfirm) {
                Button("Khôi phục", role: .destructive) {
                    appState.resetAllSettings()
                }
                Button("Hủy", role: .cancel) {}
            } message: {
                Text("Toàn bộ mẫu dấu, ghi chú và thời gian/vị trí/thời tiết chỉnh tay sẽ trở về mặc định.")
            }
        }
    }
}
