import SwiftUI

struct SettingsSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var showResetConfirm = false

    var body: some View {
        NavigationView {
            Form {
                Section("Camera") {
                    Toggle("Hiện lưới bố cục 3×3", isOn: $appState.captureSettings.showGrid)
                    Toggle("Lật ảnh camera trước đúng góc nhìn", isOn: $appState.captureSettings.mirrorFrontCamera)
                    Toggle("Lưu thêm 1 bản ảnh gốc không dấu", isOn: $appState.captureSettings.saveOriginalCopy)
                }

                Section("Cài đặt dấu mặc định") {
                    Button(role: .destructive) {
                        showResetConfirm = true
                    } label: {
                        Label("Khôi phục cài đặt mặc định", systemImage: "arrow.counterclockwise")
                    }
                }

                Section("Hướng dẫn chứng chỉ & Quyền ứng dụng") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("NgọcTime • Phiên bản 1.0.0")
                            .font(.subheadline.weight(.semibold))
                        Text("Đóng gói tối ưu cho cài đặt qua chứng chỉ trên iPhone (ESign, GBox, Feather, KSign, Scarlet). Để GPS và Lưu ảnh hoạt động ổn định, hãy cho phép đầy đủ quyền Camera, Micro, Vị trí và Thư viện ảnh.")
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
            .alert("Khôi phục mặc định?", isPresented: $showResetConfirm) {
                Button("Khôi phục", role: .destructive) {
                    appState.resetAllSettings()
                }
                Button("Hủy", role: .cancel) {}
            } message: {
                Text("Toàn bộ mẫu dấu, ghi chú và thời gian/vị trí chỉnh tay sẽ trở về mặc định.")
            }
        }
    }
}
