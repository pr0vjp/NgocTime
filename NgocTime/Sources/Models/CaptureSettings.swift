import Foundation
import UIKit

enum CaptureMode: String, CaseIterable, Codable, Identifiable {
    case photo
    case video

    var id: String { rawValue }

    var title: String {
        switch self {
        case .photo: return "Ảnh"
        case .video: return "Video"
        }
    }
}

enum AspectRatioOption: String, CaseIterable, Codable, Identifiable {
    case ratio4x3
    case ratio16x9
    case ratio1x1

    var id: String { rawValue }

    var label: String {
        switch self {
        case .ratio4x3: return "4:3"
        case .ratio16x9: return "16:9"
        case .ratio1x1: return "1:1"
        }
    }

    /// Tỷ lệ chiều rộng / chiều cao ở chế độ dọc (portrait).
    var portraitWidthOverHeight: CGFloat {
        switch self {
        case .ratio4x3: return 3.0 / 4.0
        case .ratio16x9: return 9.0 / 16.0
        case .ratio1x1: return 1.0
        }
    }

    /// Tỷ lệ chiều rộng / chiều cao ở chế độ ngang (landscape).
    var landscapeWidthOverHeight: CGFloat {
        switch self {
        case .ratio4x3: return 4.0 / 3.0
        case .ratio16x9: return 16.0 / 9.0
        case .ratio1x1: return 1.0
        }
    }
}

enum FlashOption: String, CaseIterable, Codable, Identifiable {
    case auto
    case on
    case off

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .auto: return "bolt.badge.a.fill"
        case .on: return "bolt.fill"
        case .off: return "bolt.slash.fill"
        }
    }

    var label: String {
        switch self {
        case .auto: return "Tự động"
        case .on: return "Bật"
        case .off: return "Tắt"
        }
    }

    func next() -> FlashOption {
        switch self {
        case .auto: return .on
        case .on: return .off
        case .off: return .auto
        }
    }
}

struct CaptureSettings: Codable, Equatable {
    var mode: CaptureMode = .photo
    var aspectRatio: AspectRatioOption = .ratio4x3
    var flash: FlashOption = .auto
    var showGrid: Bool = true
    var mirrorFrontCamera: Bool = true
    var saveOriginalCopy: Bool = false
    var videoQualityHigh: Bool = true
    var filter: CameraFilter = .original
    var timer: TimerOption = .off
    var exposureBias: Float = 0.0
    var autoRotateWatermark: Bool = true

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = try c.decodeIfPresent(CaptureMode.self, forKey: .mode) ?? .photo
        aspectRatio = try c.decodeIfPresent(AspectRatioOption.self, forKey: .aspectRatio) ?? .ratio4x3
        flash = try c.decodeIfPresent(FlashOption.self, forKey: .flash) ?? .auto
        showGrid = try c.decodeIfPresent(Bool.self, forKey: .showGrid) ?? true
        mirrorFrontCamera = try c.decodeIfPresent(Bool.self, forKey: .mirrorFrontCamera) ?? true
        saveOriginalCopy = try c.decodeIfPresent(Bool.self, forKey: .saveOriginalCopy) ?? false
        videoQualityHigh = try c.decodeIfPresent(Bool.self, forKey: .videoQualityHigh) ?? true
        filter = try c.decodeIfPresent(CameraFilter.self, forKey: .filter) ?? .original
        timer = try c.decodeIfPresent(TimerOption.self, forKey: .timer) ?? .off
        exposureBias = try c.decodeIfPresent(Float.self, forKey: .exposureBias) ?? 0.0
        autoRotateWatermark = try c.decodeIfPresent(Bool.self, forKey: .autoRotateWatermark) ?? true
    }
}

/// Bản ghi bền vững của ảnh/video trong Album NgọcTime.
struct AlbumMediaRecord: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var filename: String
    var thumbnailFilename: String
    var isVideo: Bool
    var createdAt: Date
    var address: String
    var templateName: String
    var note: String
    var durationSeconds: Double?
}

enum CapturedMediaKind {
    case photo(UIImage)
    case video(URL)
}

struct RecentMediaItem: Identifiable {
    let id = UUID()
    let createdAt: Date
    let kind: CapturedMediaKind
    let thumbnail: UIImage
}
