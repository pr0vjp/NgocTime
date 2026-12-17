import SwiftUI
import AVKit

struct MediaPreviewSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedIndex: Int = 0
    @State private var sharePayload: SharePayload?

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                if appState.recentItems.isEmpty {
                    Spacer()
                    Text("Chưa có ảnh hoặc video nào trong phiên này.")
                        .foregroundColor(.secondary)
                    Spacer()
                } else {
                    let current = appState.recentItems[min(selectedIndex, appState.recentItems.count - 1)]

                    TabView(selection: $selectedIndex) {
                        ForEach(Array(appState.recentItems.enumerated()), id: \.element.id) { idx, item in
                            Group {
                                switch item.kind {
                                case .photo(let image):
                                    Image(uiImage: image)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .padding(8)
                                case .video(let url):
                                    VideoPlayer(player: AVPlayer(url: url))
                                        .padding(8)
                                }
                            }
                            .tag(idx)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .automatic))

                    HStack(spacing: 16) {
                        Button {
                            switch current.kind {
                            case .photo(let img):
                                sharePayload = SharePayload(items: [img])
                            case .video(let url):
                                sharePayload = SharePayload(items: [url])
                            }
                        } label: {
                            Label("Chia sẻ", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color(hex: appState.config.accentHex))
                                .foregroundColor(.black)
                                .cornerRadius(12)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 12)
                }
            }
            .navigationTitle("Đã chụp & quay")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
            .sheet(item: $sharePayload) { payload in
                ActivityShareView(items: payload.items)
            }
        }
    }
}

private struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}
