import Foundation

/// 8 bộ lọc màu chụp ảnh & đóng dấu ảnh có sẵn.
enum CameraFilter: String, CaseIterable, Codable, Identifiable {
    case original
    case vivid
    case warm
    case cool
    case document
    case bright
    case film
    case bw

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .original: return "Gốc"
        case .vivid: return "Rực rỡ"
        case .warm: return "Ấm áp"
        case .cool: return "Mát mẻ"
        case .document: return "Công trường"
        case .bright: return "Tươi sáng"
        case .film: return "Phim cổ"
        case .bw: return "Đen trắng"
        }
    }

    var previewHex: String {
        switch self {
        case .original: return "#94A3B8"
        case .vivid: return "#F59E0B"
        case .warm: return "#FB923C"
        case .cool: return "#38BDF8"
        case .document: return "#10B981"
        case .bright: return "#FDE047"
        case .film: return "#C084FC"
        case .bw: return "#E2E8F0"
        }
    }

    var previewSaturation: Double {
        switch self {
        case .original: return 1.0
        case .vivid: return 1.32
        case .warm: return 1.12
        case .cool: return 1.05
        case .document: return 0.90
        case .bright: return 1.12
        case .film: return 0.78
        case .bw: return 0.0
        }
    }

    var previewContrast: Double {
        switch self {
        case .original: return 1.0
        case .vivid: return 1.12
        case .warm: return 1.04
        case .cool: return 1.04
        case .document: return 1.24
        case .bright: return 1.05
        case .film: return 1.08
        case .bw: return 1.16
        }
    }

    var previewBrightness: Double {
        switch self {
        case .bright: return 0.07
        case .document: return 0.04
        default: return 0.0
        }
    }
}

/// Chế độ hẹn giờ chụp ảnh.
enum TimerOption: Int, CaseIterable, Codable, Identifiable {
    case off = 0
    case sec3 = 3
    case sec5 = 5
    case sec10 = 10

    var id: Int { rawValue }

    var label: String {
        rawValue == 0 ? "Tắt" : "\(rawValue)s"
    }

    func next() -> TimerOption {
        let all = Self.allCases
        if let idx = all.firstIndex(of: self) {
            return all[(idx + 1) % all.count]
        }
        return .off
    }
}
