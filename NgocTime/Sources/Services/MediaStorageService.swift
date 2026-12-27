import Foundation
import UIKit

/// Lưu trữ bền vững toàn bộ ảnh/video đã chụp trong thư mục Documents/NgocTimeAlbum/ (xem được trong ứng dụng Tệp/Files).
enum MediaStorageService {
    private static let folderName = "NgocTimeAlbum"
    private static let indexFilename = "index.json"
    private static let thumbnailCache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 120
        return c
    }()

    static var albumDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent(folderName, isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private static var indexURL: URL {
        albumDirectory.appendingPathComponent(indexFilename)
    }

    static func loadRecords() -> [AlbumMediaRecord] {
        guard let data = try? Data(contentsOf: indexURL),
              let records = try? JSONDecoder().decode([AlbumMediaRecord].self, from: data) else {
            return []
        }
        // Lọc bỏ mục bị thiếu file nếu người dùng tự xóa trong ứng dụng Tệp
        return records.filter { FileManager.default.fileExists(atPath: fileURL(for: $0.filename).path) }
    }

    static func saveRecords(_ records: [AlbumMediaRecord]) {
        if let data = try? JSONEncoder().encode(records) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    static func fileURL(for filename: String) -> URL {
        albumDirectory.appendingPathComponent(filename)
    }

    static func savePhoto(
        _ image: UIImage,
        address: String,
        templateName: String,
        note: String
    ) -> AlbumMediaRecord? {
        let id = UUID()
        let imgName = "NT_\(id.uuidString).jpg"
        let thumbName = "NT_thumb_\(id.uuidString).jpg"

        guard let fullData = image.jpegData(compressionQuality: 0.92) else { return nil }
        let thumb = makeThumbnail(from: image)
        guard let thumbData = thumb.jpegData(compressionQuality: 0.78) else { return nil }

        do {
            try fullData.write(to: fileURL(for: imgName), options: .atomic)
            try thumbData.write(to: fileURL(for: thumbName), options: .atomic)
        } catch {
            return nil
        }

        return AlbumMediaRecord(
            id: id,
            filename: imgName,
            thumbnailFilename: thumbName,
            isVideo: false,
            createdAt: Date(),
            address: address,
            templateName: templateName,
            note: note,
            durationSeconds: nil
        )
    }

    static func saveVideo(
        from tempURL: URL,
        thumbnail: UIImage,
        durationSeconds: Double,
        address: String,
        templateName: String,
        note: String
    ) -> AlbumMediaRecord? {
        let id = UUID()
        let videoName = "NT_\(id.uuidString).mp4"
        let thumbName = "NT_thumb_\(id.uuidString).jpg"
        let dstURL = fileURL(for: videoName)

        do {
            try? FileManager.default.removeItem(at: dstURL)
            try FileManager.default.copyItem(at: tempURL, to: dstURL)
            if let thumbData = makeThumbnail(from: thumbnail).jpegData(compressionQuality: 0.78) {
                try thumbData.write(to: fileURL(for: thumbName), options: .atomic)
            }
        } catch {
            return nil
        }

        return AlbumMediaRecord(
            id: id,
            filename: videoName,
            thumbnailFilename: thumbName,
            isVideo: true,
            createdAt: Date(),
            address: address,
            templateName: templateName,
            note: note,
            durationSeconds: durationSeconds
        )
    }

    static func loadImage(for filename: String) -> UIImage? {
        UIImage(contentsOfFile: fileURL(for: filename).path)
    }

    /// Tải thumbnail có bộ đệm RAM (NSCache) giúp lưới Album cuộn mượt, không nhấp nháy.
    static func loadThumbnail(for filename: String) -> UIImage? {
        let key = filename as NSString
        if let cached = thumbnailCache.object(forKey: key) {
            return cached
        }
        guard let img = UIImage(contentsOfFile: fileURL(for: filename).path) else {
            return nil
        }
        thumbnailCache.setObject(img, forKey: key)
        return img
    }

    static func deleteRecord(_ record: AlbumMediaRecord) {
        thumbnailCache.removeObject(forKey: record.thumbnailFilename as NSString)
        try? FileManager.default.removeItem(at: fileURL(for: record.filename))
        try? FileManager.default.removeItem(at: fileURL(for: record.thumbnailFilename))
    }

    static func albumSizeBytes() -> Int64 {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: albumDirectory, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        return urls.reduce(Int64(0)) { acc, url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return acc + Int64(size)
        }
    }

    static func clearTemporaryCache() {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory
        if let items = try? fm.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil) {
            for item in items where item.lastPathComponent.hasPrefix("NgocTime_") {
                try? fm.removeItem(at: item)
            }
        }
    }

    private static func makeThumbnail(from image: UIImage) -> UIImage {
        let size = CGSize(width: 320, height: 320)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            let aspect = max(size.width / max(1, image.size.width), size.height / max(1, image.size.height))
            let drawSize = CGSize(width: image.size.width * aspect, height: image.size.height * aspect)
            let origin = CGPoint(x: (size.width - drawSize.width) / 2, y: (size.height - drawSize.height) / 2)
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }
}
