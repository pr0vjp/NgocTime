import SwiftUI
import AVKit

/// Album quản lý ảnh & video NgọcTime bền vững (lưới 3 cột, lọc Ảnh/Video, chọn nhiều mục, xem chi tiết).
struct MediaPreviewSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    enum MediaFilterTab: String, CaseIterable, Identifiable {
        case all = "Tất cả"
        case photos = "Ảnh"
        case videos = "Video"
        var id: String { rawValue }
    }

    @State private var activeTab: MediaFilterTab = .all
    @State private var isSelecting = false
    @State private var selectedIds = Set<UUID>()
    @State private var detailRecord: AlbumMediaRecord?
    @State private var sharePayload: SharePayload?
    @State private var showDeleteConfirm = false

    private var filteredRecords: [AlbumMediaRecord] {
        switch activeTab {
        case .all: return appState.albumRecords
        case .photos: return appState.albumRecords.filter { !$0.isVideo }
        case .videos: return appState.albumRecords.filter { $0.isVideo }
        }
    }

    private let gridColumns = [
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4)
    ]

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                Picker("Lọc", selection: $activeTab) {
                    ForEach(MediaFilterTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if filteredRecords.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "photo.stack")
                            .font(.system(size: 44))
                            .foregroundColor(.secondary)
                        Text("Chưa có ảnh hoặc video nào trong mục này.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(columns: gridColumns, spacing: 4) {
                            ForEach(filteredRecords) { record in
                                albumCell(record)
                            }
                        }
                        .padding(4)
                    }
                }

                if isSelecting && !selectedIds.isEmpty {
                    HStack(spacing: 12) {
                        Button {
                            shareSelected()
                        } label: {
                            Label("Chia sẻ (\(selectedIds.count))", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Color(hex: appState.config.accentHex))
                                .foregroundColor(.black)
                                .cornerRadius(10)
                        }

                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label("Xóa", systemImage: "trash")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 18)
                                .padding(.vertical, 11)
                                .background(Color.red.opacity(0.2))
                                .foregroundColor(.red)
                                .cornerRadius(10)
                        }
                    }
                    .padding()
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                }
            }
            .navigationTitle("Album NgọcTime (\(appState.albumRecords.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(isSelecting ? "Hủy chọn" : "Chọn") {
                        isSelecting.toggle()
                        if !isSelecting { selectedIds.removeAll() }
                    }
                    .disabled(filteredRecords.isEmpty)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Đóng") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .sheet(item: $detailRecord) { rec in
                AlbumDetailView(record: rec) {
                    appState.deleteAlbumRecords(ids: [rec.id])
                    detailRecord = nil
                }
            }
            .sheet(item: $sharePayload) { payload in
                ActivityShareView(items: payload.items)
            }
            .alert("Xóa \(selectedIds.count) mục đã chọn?", isPresented: $showDeleteConfirm) {
                Button("Xóa", role: .destructive) {
                    appState.deleteAlbumRecords(ids: selectedIds)
                    selectedIds.removeAll()
                    isSelecting = false
                }
                Button("Hủy", role: .cancel) {}
            }
        }
    }

    private func albumCell(_ record: AlbumMediaRecord) -> some View {
        let isChecked = selectedIds.contains(record.id)
        return Button {
            if isSelecting {
                if isChecked { selectedIds.remove(record.id) } else { selectedIds.insert(record.id) }
            } else {
                detailRecord = record
            }
        } label: {
            GeometryReader { geo in
                ZStack(alignment: .bottomTrailing) {
                    if let thumb = MediaStorageService.loadThumbnail(for: record.thumbnailFilename) {
                        Image(uiImage: thumb)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: geo.size.width, height: geo.size.width)
                            .clipped()
                    } else {
                        Color.gray.opacity(0.3)
                    }

                    if record.isVideo {
                        HStack(spacing: 3) {
                            Image(systemName: "video.fill")
                                .font(.system(size: 9))
                            if let dur = record.durationSeconds, dur > 0 {
                                Text(DateFormatters.formattedDuration(dur))
                                    .font(.system(size: 9, weight: .bold).monospacedDigit())
                            }
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.68))
                        .cornerRadius(4)
                        .padding(4)
                    }

                    if isSelecting {
                        VStack {
                            HStack {
                                Spacer()
                                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundColor(isChecked ? Color(hex: appState.config.accentHex) : .white)
                                    .shadow(radius: 3)
                                    .padding(6)
                            }
                            Spacer()
                        }
                    }
                }
            }
            .aspectRatio(1, contentMode: .fit)
        }
    }

    private func shareSelected() {
        var items: [Any] = []
        for rec in appState.albumRecords where selectedIds.contains(rec.id) {
            if rec.isVideo {
                items.append(MediaStorageService.fileURL(for: rec.filename))
            } else if let img = MediaStorageService.loadImage(for: rec.filename) {
                items.append(img)
            }
        }
        if !items.isEmpty {
            sharePayload = SharePayload(items: items)
        }
    }
}

private struct AlbumDetailView: View {
    let record: AlbumMediaRecord
    var onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var sharePayload: SharePayload?
    @State private var zoomScale: CGFloat = 1.0
    @State private var toastMsg: String?

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                Group {
                    if record.isVideo {
                        VideoPlayer(player: AVPlayer(url: MediaStorageService.fileURL(for: record.filename)))
                    } else if let image = MediaStorageService.loadImage(for: record.filename) {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .scaleEffect(zoomScale)
                            .gesture(
                                MagnificationGesture()
                                    .onChanged { val in
                                        zoomScale = min(4.0, max(1.0, val))
                                    }
                                    .onEnded { _ in
                                        withAnimation(.spring()) { zoomScale = max(1.0, zoomScale) }
                                    }
                            )
                            .onTapGesture(count: 2) {
                                withAnimation(.spring()) { zoomScale = zoomScale > 1.2 ? 1.0 : 2.2 }
                            }
                    } else {
                        Text("Không tìm thấy tệp gốc.")
                            .foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(DateFormatters.formattedDate(record.createdAt, includeWeekday: true)) • \(DateFormatters.formattedTime(record.createdAt, showSeconds: true, use24Hour: true))")
                        .font(.caption.weight(.semibold))
                    if !record.address.isEmpty {
                        Text("📍 \(record.address)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Mẫu: \(record.templateName)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        if !record.note.isEmpty {
                            Text("• 📝 \(record.note)")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    if let msg = toastMsg {
                        Text(msg)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.green)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)

                HStack(spacing: 10) {
                    Button {
                        if record.isVideo {
                            sharePayload = SharePayload(items: [MediaStorageService.fileURL(for: record.filename)])
                        } else if let img = MediaStorageService.loadImage(for: record.filename) {
                            sharePayload = SharePayload(items: [img])
                        }
                    } label: {
                        Label("Chia sẻ", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color(hex: "#FFB800"))
                            .foregroundColor(.black)
                            .cornerRadius(10)
                    }

                    Button {
                        saveToPhotos()
                    } label: {
                        Label("Lưu Ảnh", systemImage: "square.and.arrow.down")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(Color(UIColor.secondarySystemGroupedBackground))
                            .cornerRadius(10)
                    }

                    Button(role: .destructive) {
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(Color.red.opacity(0.18))
                            .foregroundColor(.red)
                            .cornerRadius(10)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 12)
            }
            .navigationTitle(record.isVideo ? "Chi tiết Video" : "Chi tiết Ảnh")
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

    private func saveToPhotos() {
        Task {
            do {
                if record.isVideo {
                    try await PhotoLibraryService.saveVideo(at: MediaStorageService.fileURL(for: record.filename))
                } else if let img = MediaStorageService.loadImage(for: record.filename) {
                    try await PhotoLibraryService.savePhoto(img)
                }
                toastMsg = "Đã lưu vào Thư viện iPhone!"
            } catch {
                toastMsg = error.localizedDescription
            }
        }
    }
}

private struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}
