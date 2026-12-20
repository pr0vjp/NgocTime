import SwiftUI
import UIKit

/// Tiện ích chuyển đổi mã màu Hex sang Color / UIColor và danh sách màu nhấn chuẩn Timemark.
extension UIColor {
    convenience init(hex: String, alpha: CGFloat = 1.0) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 3:
            (r, g, b) = ((int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (r, g, b) = (int >> 16, int >> 8 & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (255, 184, 0)
        }
        self.init(
            red: CGFloat(r) / 255.0,
            green: CGFloat(g) / 255.0,
            blue: CGFloat(b) / 255.0,
            alpha: alpha
        )
    }
}

extension Color {
    init(hex: String, opacity: Double = 1.0) {
        self.init(uiColor: UIColor(hex: hex, alpha: CGFloat(opacity)))
    }
}

struct AccentColorPreset: Identifiable, Hashable {
    let id: String
    let name: String
    let hex: String

    static let presets: [AccentColorPreset] = [
        AccentColorPreset(id: "amber", name: "Vàng", hex: "#FFB800"),
        AccentColorPreset(id: "emerald", name: "Ngọc", hex: "#00C2A8"),
        AccentColorPreset(id: "blue", name: "Xanh dương", hex: "#2F80ED"),
        AccentColorPreset(id: "coral", name: "Đỏ cam", hex: "#FF5733"),
        AccentColorPreset(id: "crimson", name: "Đỏ đậm", hex: "#EF4444"),
        AccentColorPreset(id: "violet", name: "Tím", hex: "#8B5CF6"),
        AccentColorPreset(id: "white", name: "Trắng", hex: "#FFFFFF")
    ]
}
