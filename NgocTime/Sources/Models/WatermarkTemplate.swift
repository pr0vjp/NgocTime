import Foundation

/// 5 mẫu giao diện đóng dấu chuyên nghiệp tương tự Timemark.
enum WatermarkTemplate: String, CaseIterable, Codable, Identifiable {
    case timemarkClassic
    case fieldReport
    case deliveryCheck
    case mapCard
    case minimal

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .timemarkClassic:
            return "Timemark Cổ điển"
        case .fieldReport:
            return "Báo cáo Công trường"
        case .deliveryCheck:
            return "Giao hàng / Check-in"
        case .mapCard:
            return "Thẻ Bản đồ lớn"
        case .minimal:
            return "Tối giản không khung"
        }
    }

    var shortDescription: String {
        switch self {
        case .timemarkClassic:
            return "Thanh màu nhấn bên trái, giờ lớn, địa chỉ & bản đồ mini"
        case .fieldReport:
            return "Khung tiêu đề dự án, đầy đủ thông tin hiện trường"
        case .deliveryCheck:
            return "Huy hiệu xác thực nổi bật, giờ & mã kiểm chứng"
        case .mapCard:
            return "Bản đồ vuông nổi bật bên trái kèm bảng thông tin"
        case .minimal:
            return "Chữ nổi trực tiếp với bóng sắc nét, gọn nhẹ"
        }
    }

    var iconName: String {
        switch self {
        case .timemarkClassic:
            return "clock.badge.checkmark.fill"
        case .fieldReport:
            return "building.2.crop.circle.fill"
        case .deliveryCheck:
            return "shippingbox.circle.fill"
        case .mapCard:
            return "map.circle.fill"
        case .minimal:
            return "textformat"
        }
    }
}

enum WatermarkPosition: String, CaseIterable, Codable, Identifiable {
    case bottomLeft
    case bottomRight
    case topLeft
    case topRight

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bottomLeft: return "Dưới Trái"
        case .bottomRight: return "Dưới Phải"
        case .topLeft: return "Trên Trái"
        case .topRight: return "Trên Phải"
        }
    }
}
