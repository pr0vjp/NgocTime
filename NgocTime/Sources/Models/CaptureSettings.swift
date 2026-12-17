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
