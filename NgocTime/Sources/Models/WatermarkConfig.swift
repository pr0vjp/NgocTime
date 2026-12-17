import Foundation

/// Địa điểm lưu sẵn để chọn nhanh khi đóng dấu thủ công.
struct SavedLocationPreset: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var label: String
    var address: String
    var latitude: Double
    var longitude: Double
    var altitude: Double
}

/// Toàn bộ cấu hình đóng dấu NgọcTime được lưu bền vững.
struct WatermarkConfig: Codable, Equatable {
    var template: WatermarkTemplate = .timemarkClassic
    var position: WatermarkPosition = .bottomLeft
    var scale: Double = 1.0
    var backgroundOpacity: Double = 0.56
    var accentHex: String = "#FFB800"

    // Các trường hiển thị
    var showTime: Bool = true
    var showSeconds: Bool = true
    var use24Hour: Bool = true
    var showDate: Bool = true
    var showWeekday: Bool = true
    var showAddress: Bool = true
    var showCoordinates: Bool = true
    var showAltitude: Bool = false
    var showMiniMap: Bool = true
    var mapHybridStyle: Bool = false
    var showProjectName: Bool = true
    var showPersonName: Bool = true
    var showNote: Bool = true
    var showVerifiedBadge: Bool = true

    // Nội dung chữ & logo tùy chỉnh
    var projectName: String = ""
    var personName: String = ""
    var note: String = ""
    var customBadgeText: String = "NgọcTime • Đã xác thực"
    var customLogoData: Data? = nil

    // Thời gian thủ công
    var useManualTime: Bool = false
    var manualBaseDate: Date = Date()
    var manualAnchorRealDate: Date = Date()
    var manualTimeTicksForward: Bool = true

    // Vị trí thủ công
    var useManualLocation: Bool = false
    var manualAddress: String = "Quận 1, TP. Hồ Chí Minh, Việt Nam"
    var manualLatitude: Double = 10.776889
    var manualLongitude: Double = 106.700806
    var manualAltitude: Double = 12.0
    var savedLocations: [SavedLocationPreset] = [
        SavedLocationPreset(
            label: "Trung tâm TP.HCM",
            address: "Phường Bến Nghé, Quận 1, TP. Hồ Chí Minh",
            latitude: 10.776889,
            longitude: 106.700806,
            altitude: 12.0
        ),
        SavedLocationPreset(
            label: "Hồ Hoàn Kiếm, Hà Nội",
            address: "Phường Hàng Trống, Quận Hoàn Kiếm, Hà Nội",
            latitude: 21.028511,
            longitude: 105.852387,
            altitude: 15.0
        )
    ]

    /// Tính thời gian hiệu lực tại thời điểm `now`.
    func effectiveDate(now: Date = Date()) -> Date {
        guard useManualTime else { return now }
        if manualTimeTicksForward {
            let elapsed = now.timeIntervalSince(manualAnchorRealDate)
            return manualBaseDate.addingTimeInterval(elapsed)
        }
        return manualBaseDate
    }

    /// Cập nhật mốc thời gian thủ công và đồng bộ lại điểm neo thời gian thực.
    mutating func setManualDate(_ targetDate: Date, now: Date = Date()) {
        manualBaseDate = targetDate
        manualAnchorRealDate = now
    }
}
