import Foundation

/// 7 mẫu tem / con dấu kiểm định phong cách Timemark đóng lên ảnh/video.
enum StampSticker: String, CaseIterable, Codable, Identifiable {
    case none
    case checkedIn
    case completed
    case delivered
    case approved
    case dailyReport
    case travelStamp
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none: return "Không dùng"
        case .checkedIn: return "Đã chấm công"
        case .completed: return "Hoàn thành"
        case .delivered: return "Đã giao hàng"
        case .approved: return "Nghiệm thu đạt"
        case .dailyReport: return "Báo cáo ngày"
        case .travelStamp: return "Check-in"
        case .custom: return "Tự nhập chữ"
        }
    }

    var badgeText: String {
        switch self {
        case .none: return ""
        case .checkedIn: return "ĐÃ CHẤM CÔNG"
        case .completed: return "HOÀN THÀNH"
        case .delivered: return "ĐÃ GIAO HÀNG"
        case .approved: return "NGHIỆM THU ĐẠT"
        case .dailyReport: return "BÁO CÁO NGÀY"
        case .travelStamp: return "CHECK-IN"
        case .custom: return "ĐÃ XÁC THỰC"
        }
    }

    var colorHex: String {
        switch self {
        case .none: return "#FFFFFF"
        case .checkedIn: return "#00C2A8"
        case .completed: return "#22C55E"
        case .delivered: return "#FF6B35"
        case .approved: return "#EF4444"
        case .dailyReport: return "#3B82F6"
        case .travelStamp: return "#FFB800"
        case .custom: return "#EF4444"
        }
    }

    var iconName: String {
        switch self {
        case .none: return "nosign"
        case .checkedIn: return "person.badge.clock.fill"
        case .completed: return "checkmark.seal.fill"
        case .delivered: return "shippingbox.fill"
        case .approved: return "rosette"
        case .dailyReport: return "doc.text.fill"
        case .travelStamp: return "mappin.and.ellipse"
        case .custom: return "pencil.and.outline"
        }
    }
}
