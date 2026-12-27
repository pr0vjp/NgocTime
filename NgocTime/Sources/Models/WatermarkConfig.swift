import Foundation

/// Chế độ nguồn Logo trên ảnh/video.
enum LogoMode: String, CaseIterable, Codable, Identifiable {
    case off
    case builtIn
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .off: return "Tắt"
        case .builtIn: return "NgọcTime"
        case .custom: return "Logo riêng"
        }
    }
}

/// Hình dạng hiển thị của Logo.
enum LogoShape: String, CaseIterable, Codable, Identifiable {
    case original
    case rounded
    case circle

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .original: return "Nguyên bản"
        case .rounded: return "Bo góc"
        case .circle: return "Hình tròn"
        }
    }
}

/// Vị trí đặt Logo trên ảnh/video.
enum LogoPlacement: String, CaseIterable, Codable, Identifiable {
    case insideCard
    case topCorner

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .insideCard: return "Trong khung dấu"
        case .topCorner: return "Góc riêng trên ảnh"
        }
    }
}

/// Địa điểm lưu sẵn để chọn nhanh khi đóng dấu thủ công.
struct SavedLocationPreset: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var label: String
    var address: String
    var latitude: Double
    var longitude: Double
    var altitude: Double
}

/// Toàn bộ cấu hình đóng dấu NgọcTime v2.4 (tương thích ngược với mọi bản cũ).
struct WatermarkConfig: Codable, Equatable {
    var template: WatermarkTemplate = .timemarkOriginal
    var position: WatermarkPosition = .bottomLeft
    var scale: Double = 1.0
    var backgroundOpacity: Double = 0.42
    var accentHex: String = "#FFB800"

    // Các trường hiển thị
    var showTime: Bool = true
    var showSeconds: Bool = false
    var use24Hour: Bool = true
    var showDate: Bool = true
    var showWeekday: Bool = true
    var showAddress: Bool = true
    var showCoordinates: Bool = false
    var showAltitude: Bool = false
    var showCompass: Bool = false
    var showWeather: Bool = false
    var showMiniMap: Bool = true
    var mapHybridStyle: Bool = false
    var showProjectName: Bool = true
    var showPersonName: Bool = true
    var showNote: Bool = true
    var showVerifiedBadge: Bool = true

    // Nội dung chữ, ca làm, tem & logo nâng cao
    var projectName: String = ""
    var personName: String = ""
    var note: String = ""
    var customBadgeText: String = "NgọcTime • Đã xác thực"
    var customLogoData: Data? = nil
    var useBuiltInBrandLogo: Bool = true
    var logoMode: LogoMode = .builtIn
    var logoShape: LogoShape = .rounded
    var logoPlacement: LogoPlacement = .insideCard
    var logoScale: Double = 1.0
    var sticker: StampSticker = .none
    var customStickerText: String = "ĐÃ XÁC THỰC"
    var attendanceShiftLabel: String = "VÀO CA"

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

    // Thời tiết & La bàn thủ công
    var useManualWeather: Bool = false
    var manualWeatherCondition: String = "Trời nắng"
    var manualTemperatureC: Double = 30.0
    var manualHumidity: Int = 65
    var useManualHeading: Bool = false
    var manualHeadingDegrees: Double = 0.0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        template = try c.decodeIfPresent(WatermarkTemplate.self, forKey: .template) ?? .timemarkOriginal
        position = try c.decodeIfPresent(WatermarkPosition.self, forKey: .position) ?? .bottomLeft
        scale = try c.decodeIfPresent(Double.self, forKey: .scale) ?? 1.0
        backgroundOpacity = try c.decodeIfPresent(Double.self, forKey: .backgroundOpacity) ?? 0.42
        accentHex = try c.decodeIfPresent(String.self, forKey: .accentHex) ?? "#FFB800"

        showTime = try c.decodeIfPresent(Bool.self, forKey: .showTime) ?? true
        showSeconds = try c.decodeIfPresent(Bool.self, forKey: .showSeconds) ?? false
        use24Hour = try c.decodeIfPresent(Bool.self, forKey: .use24Hour) ?? true
        showDate = try c.decodeIfPresent(Bool.self, forKey: .showDate) ?? true
        showWeekday = try c.decodeIfPresent(Bool.self, forKey: .showWeekday) ?? true
        showAddress = try c.decodeIfPresent(Bool.self, forKey: .showAddress) ?? true
        showCoordinates = try c.decodeIfPresent(Bool.self, forKey: .showCoordinates) ?? false
        showAltitude = try c.decodeIfPresent(Bool.self, forKey: .showAltitude) ?? false
        showCompass = try c.decodeIfPresent(Bool.self, forKey: .showCompass) ?? false
        showWeather = try c.decodeIfPresent(Bool.self, forKey: .showWeather) ?? false
        showMiniMap = try c.decodeIfPresent(Bool.self, forKey: .showMiniMap) ?? true
        mapHybridStyle = try c.decodeIfPresent(Bool.self, forKey: .mapHybridStyle) ?? false
        showProjectName = try c.decodeIfPresent(Bool.self, forKey: .showProjectName) ?? true
        showPersonName = try c.decodeIfPresent(Bool.self, forKey: .showPersonName) ?? true
        showNote = try c.decodeIfPresent(Bool.self, forKey: .showNote) ?? true
        showVerifiedBadge = try c.decodeIfPresent(Bool.self, forKey: .showVerifiedBadge) ?? true

        projectName = try c.decodeIfPresent(String.self, forKey: .projectName) ?? ""
        personName = try c.decodeIfPresent(String.self, forKey: .personName) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        customBadgeText = try c.decodeIfPresent(String.self, forKey: .customBadgeText) ?? "NgọcTime • Đã xác thực"
        customLogoData = try c.decodeIfPresent(Data.self, forKey: .customLogoData)
        useBuiltInBrandLogo = try c.decodeIfPresent(Bool.self, forKey: .useBuiltInBrandLogo) ?? true

        if let savedMode = try c.decodeIfPresent(LogoMode.self, forKey: .logoMode) {
            logoMode = savedMode
        } else if customLogoData != nil {
            logoMode = .custom
        } else {
            logoMode = useBuiltInBrandLogo ? .builtIn : .off
        }
        logoShape = try c.decodeIfPresent(LogoShape.self, forKey: .logoShape) ?? .rounded
        logoPlacement = try c.decodeIfPresent(LogoPlacement.self, forKey: .logoPlacement) ?? .insideCard
        logoScale = try c.decodeIfPresent(Double.self, forKey: .logoScale) ?? 1.0

        sticker = try c.decodeIfPresent(StampSticker.self, forKey: .sticker) ?? .none
        customStickerText = try c.decodeIfPresent(String.self, forKey: .customStickerText) ?? "ĐÃ XÁC THỰC"
        attendanceShiftLabel = try c.decodeIfPresent(String.self, forKey: .attendanceShiftLabel) ?? "VÀO CA"

        useManualTime = try c.decodeIfPresent(Bool.self, forKey: .useManualTime) ?? false
        manualBaseDate = try c.decodeIfPresent(Date.self, forKey: .manualBaseDate) ?? Date()
        manualAnchorRealDate = try c.decodeIfPresent(Date.self, forKey: .manualAnchorRealDate) ?? Date()
        manualTimeTicksForward = try c.decodeIfPresent(Bool.self, forKey: .manualTimeTicksForward) ?? true

        useManualLocation = try c.decodeIfPresent(Bool.self, forKey: .useManualLocation) ?? false
        manualAddress = try c.decodeIfPresent(String.self, forKey: .manualAddress) ?? "Quận 1, TP. Hồ Chí Minh, Việt Nam"
        manualLatitude = try c.decodeIfPresent(Double.self, forKey: .manualLatitude) ?? 10.776889
        manualLongitude = try c.decodeIfPresent(Double.self, forKey: .manualLongitude) ?? 106.700806
        manualAltitude = try c.decodeIfPresent(Double.self, forKey: .manualAltitude) ?? 12.0
        savedLocations = try c.decodeIfPresent([SavedLocationPreset].self, forKey: .savedLocations) ?? []

        useManualWeather = try c.decodeIfPresent(Bool.self, forKey: .useManualWeather) ?? false
        manualWeatherCondition = try c.decodeIfPresent(String.self, forKey: .manualWeatherCondition) ?? "Trời nắng"
        manualTemperatureC = try c.decodeIfPresent(Double.self, forKey: .manualTemperatureC) ?? 30.0
        manualHumidity = try c.decodeIfPresent(Int.self, forKey: .manualHumidity) ?? 65
        useManualHeading = try c.decodeIfPresent(Bool.self, forKey: .useManualHeading) ?? false
        manualHeadingDegrees = try c.decodeIfPresent(Double.self, forKey: .manualHeadingDegrees) ?? 0.0
    }

    func effectiveDate(now: Date = Date()) -> Date {
        guard useManualTime else { return now }
        if manualTimeTicksForward {
            let elapsed = now.timeIntervalSince(manualAnchorRealDate)
            return manualBaseDate.addingTimeInterval(elapsed)
        }
        return manualBaseDate
    }

    mutating func setManualDate(_ targetDate: Date, now: Date = Date()) {
        manualBaseDate = targetDate
        manualAnchorRealDate = now
    }

    mutating func applyCleanPreset() {
        showTime = true
        showSeconds = false
        showDate = true
        showWeekday = true
        showAddress = true
        showMiniMap = true
        showCoordinates = false
        showAltitude = false
        showCompass = false
        showWeather = false
        showVerifiedBadge = true
        showNote = true
        showProjectName = true
        showPersonName = true
        sticker = .none
    }
}
