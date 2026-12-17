import UIKit
import Photos
import ImageIO
import CoreLocation

struct ExtractedExifMetadata {
    var date: Date?
    var coordinate: CLLocationCoordinate2D?
    var altitude: Double?
}

/// Lưu ảnh/video vào Thư viện ảnh iPhone (ưu tiên album NgọcTime) và đọc EXIF ảnh nhập.
enum PhotoLibraryService {
    static let albumName = "NgọcTime"

    enum SaveError: LocalizedError {
        case denied
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .denied:
                return "Ứng dụng chưa được cấp quyền lưu vào Thư viện ảnh."
            case .failed(let message):
                return message
            }
        }
    }

    static func savePhoto(_ image: UIImage) async throws {
        let status = await requestAddOrReadWriteAuthorization()
        guard status == .authorized || status == .limited else {
            throw SaveError.denied
        }
        try await performSave(canManageAlbums: status == .authorized) {
            PHAssetChangeRequest.creationRequestForAsset(from: image)
        }
    }

    static func saveVideo(at url: URL) async throws {
        let status = await requestAddOrReadWriteAuthorization()
        guard status == .authorized || status == .limited else {
            throw SaveError.denied
        }
        try await performSave(canManageAlbums: status == .authorized) {
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        }
    }

    private static func requestAddOrReadWriteAuthorization() async -> PHAuthorizationStatus {
        let currentReadWrite = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if currentReadWrite == .authorized || currentReadWrite == .limited {
            return currentReadWrite
        }
        let addOnly = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if addOnly == .authorized {
            return .limited
        }
        let requested = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if requested == .authorized || requested == .limited {
            return requested
        }
        return await PHPhotoLibrary.requestAuthorization(for: .addOnly)
    }

    private static func performSave(
        canManageAlbums: Bool,
        creationBlock: @escaping () -> PHAssetChangeRequest?
    ) async throws {
        let album: PHAssetCollection? = canManageAlbums ? fetchOrCreateAlbum() : nil
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                guard let request = creationBlock(),
                      let placeholder = request.placeholderForCreatedAsset else {
                    return
                }
                if let album = album,
                   let albumChange = PHAssetCollectionChangeRequest(for: album) {
                    albumChange.addAssets([placeholder] as NSArray)
                }
            }, completionHandler: { success, error in
                if success {
                    continuation.resume(returning: ())
                } else {
                    continuation.resume(throwing: SaveError.failed(error?.localizedDescription ?? "Không thể lưu vào Thư viện ảnh."))
                }
            })
        }
    }

    private static func fetchOrCreateAlbum() -> PHAssetCollection? {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "title = %@", albumName)
        let existing = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: options)
        if let first = existing.firstObject {
            return first
        }
        var placeholder: PHObjectPlaceholder?
        try? PHPhotoLibrary.shared().performChangesAndWait {
            let request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: albumName)
            placeholder = request.placeholderForCreatedAssetCollection
        }
        if let id = placeholder?.localIdentifier {
            return PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [id], options: nil).firstObject
        }
        return nil
    }

    /// Trích xuất ngày giờ chụp và tọa độ GPS từ dữ liệu ảnh gốc (EXIF).
    static func extractExifMetadata(from data: Data) -> ExtractedExifMetadata {
        var result = ExtractedExifMetadata()
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return result
        }

        if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any] {
            if let dateStr = (exif[kCGImagePropertyExifDateTimeOriginal] as? String)
                ?? (exif[kCGImagePropertyExifDateTimeDigitized] as? String) {
                result.date = DateFormatters.parseExifDate(dateStr)
            }
        }
        if result.date == nil,
           let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any],
           let dateStr = tiff[kCGImagePropertyTIFFDateTime] as? String {
            result.date = DateFormatters.parseExifDate(dateStr)
        }

        if let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any],
           let latVal = gps[kCGImagePropertyGPSLatitude] as? Double,
           let lonVal = gps[kCGImagePropertyGPSLongitude] as? Double {
            let latRef = (gps[kCGImagePropertyGPSLatitudeRef] as? String) ?? "N"
            let lonRef = (gps[kCGImagePropertyGPSLongitudeRef] as? String) ?? "E"
            let lat = (latRef.uppercased() == "S") ? -abs(latVal) : abs(latVal)
            let lon = (lonRef.uppercased() == "W") ? -abs(lonVal) : abs(lonVal)
            result.coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            if let alt = gps[kCGImagePropertyGPSAltitude] as? Double {
                let altRef = gps[kCGImagePropertyGPSAltitudeRef] as? Int ?? 0
                result.altitude = (altRef == 1) ? -alt : alt
            }
        }
        return result
    }
}
