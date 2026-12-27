import Foundation

/// Danh mục lọc mẫu dấu giống Timemark.
enum WatermarkCategory: String, CaseIterable, Codable, Identifiable {
    case all
    case attendance
    case construction
    case delivery
    case mapGps
    case travel

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all: return "Tất cả"
        case .attendance: return "Chấm công"
        case .construction: return "Công trường"
        case .delivery: return "Giao hàng"
        case .mapGps: return "Bản đồ / GPS"
        case .travel: return "Riêng biệt / Đẹp"
        }
    }
}

/// 14 mẫu giao diện đóng dấu chuyên nghiệp (gồm Timemark Chuẩn Gốc & các mẫu thiết kế riêng biệt).
enum WatermarkTemplate: String, CaseIterable, Codable, Identifiable {
    case timemarkOriginal
    case timemarkClassic
    case corporateBlue
    case leicaFrame
    case glassPill
    case attendancePro
    case fieldReport
    case inspectionGrid
    case deliveryCheck
    case logisticsBadge
    case mapCard
    case compassRadar
    case travelPostcard
    case minimal

    var id: String { rawValue }

    var category: WatermarkCategory {
        switch self {
        case .timemarkOriginal, .timemarkClassic, .corporateBlue, .attendancePro:
            return .attendance
        case .fieldReport, .inspectionGrid:
            return .construction
        case .deliveryCheck, .logisticsBadge:
            return .delivery
        case .mapCard, .compassRadar:
            return .mapGps
        case .leicaFrame, .glassPill, .travelPostcard, .minimal:
            return .travel
        }
    }

    var displayName: String {
        switch self {
        case .timemarkOriginal: return "Timemark Chuẩn Gốc"
        case .timemarkClassic: return "Timemark Khung Mờ"
        case .corporateBlue: return "Thẻ Chấm Công Xanh"
        case .leicaFrame: return "Khung Leica Studio"
        case .glassPill: return "Kính Mờ iOS"
        case .attendancePro: return "Chấm công Ca làm"
        case .fieldReport: return "Báo cáo Công trường"
        case .inspectionGrid: return "Bảng Nghiệm thu"
        case .deliveryCheck: return "Giao hàng / Check-in"
        case .logisticsBadge: return "Thẻ Giao vận"
        case .mapCard: return "Thẻ Bản đồ lớn"
        case .compassRadar: return "La bàn & Tọa độ"
        case .travelPostcard: return "Du lịch Check-in"
        case .minimal: return "Tối giản không khung"
        }
    }

    var shortDescription: String {
        switch self {
        case .timemarkOriginal:
            return "Giống hệt Timemark gốc: giờ lớn | vạch vàng | ngày & thứ 2 dòng, địa chỉ thoáng sắc nét"
        case .timemarkClassic:
            return "Thanh màu nhấn bên trái, giờ lớn, khung mờ tự co gọn vừa khít chữ"
        case .corporateBlue:
            return "Thẻ chấm công công ty xanh dương – trắng chữ đen cực dễ đọc khi làm báo cáo"
        case .leicaFrame:
            return "Phong cách máy ảnh Leica sang trọng với chấm đỏ, logo & thông số gọn gàng"
        case .glassPill:
            return "Thẻ kính mờ bo tròn hiện đại kiểu iOS với viền sáng tinh tế"
        case .attendancePro:
            return "Nhãn ca làm (VÀO CA/TAN CA), giờ lớn, tên nhân viên & bản đồ mini"
        case .fieldReport:
            return "Khung tiêu đề dự án, đầy đủ thông tin hiện trường & mã kiểm chứng"
        case .inspectionGrid:
            return "Bảng kẻ ô 2 cột chuyên nghiệp cho kỹ sư & giám sát công trình"
        case .deliveryCheck:
            return "Huy hiệu xác thực nổi bật, giờ & mã kiểm chứng đơn hàng"
        case .logisticsBadge:
            return "Khung viền sắc nét tối ưu cho giao vận, bàn giao & chụp kiện hàng"
        case .mapCard:
            return "Bản đồ vuông nổi bật bên trái kèm bảng thông tin tự co gọn"
        case .compassRadar:
            return "Vòng tròn la bàn vector trực quan, góc hướng Bắc, tọa độ & thời tiết"
        case .travelPostcard:
            return "Phong cách tạp chí du lịch thanh lịch kèm nhiệt độ & địa danh"
        case .minimal:
            return "Chữ nổi trực tiếp với bóng sắc nét, siêu gọn nhẹ"
        }
    }

    var iconName: String {
        switch self {
        case .timemarkOriginal: return "checkmark.seal.fill"
        case .timemarkClassic: return "clock.badge.checkmark.fill"
        case .corporateBlue: return "person.text.rectangle.fill"
        case .leicaFrame: return "camera.aperture"
        case .glassPill: return "sparkles.rectangle.stack.fill"
        case .attendancePro: return "person.crop.rectangle.badge.plus"
        case .fieldReport: return "building.2.crop.circle.fill"
        case .inspectionGrid: return "tablecells.fill"
        case .deliveryCheck: return "shippingbox.circle.fill"
        case .logisticsBadge: return "box.truck.badge.clock.fill"
        case .mapCard: return "map.circle.fill"
        case .compassRadar: return "safari.fill"
        case .travelPostcard: return "sun.max.circle.fill"
        case .minimal: return "textformat"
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
