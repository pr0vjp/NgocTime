import UIKit

/// Dữ liệu tức thời tại thời điểm chụp ảnh / quay video để đóng dấu nhất quán.
struct StampData {
    var date: Date
    var address: String
    var latitude: Double
    var longitude: Double
    var altitude: Double
    var hasValidLocation: Bool
    var mapSnapshot: UIImage?
    var customLogo: UIImage?
    var verificationCode: String

    var coordinatesText: String {
        guard hasValidLocation else { return "Đang lấy tọa độ GPS..." }
        let latDir = latitude >= 0 ? "B" : "N"
        let lonDir = longitude >= 0 ? "Đ" : "T"
        return String(format: "%.6f° %@, %.6f° %@", abs(latitude), latDir, abs(longitude), lonDir)
    }

    var altitudeText: String {
        String(format: "Độ cao: %.0f m", altitude)
    }

    static func makeVerificationCode(from date: Date, lat: Double, lon: Double) -> String {
        let sec = Int(date.timeIntervalSince1970)
        let hash = abs((sec &* 31) ^ Int((lat * 10000).rounded()) ^ Int((lon * 10000).rounded()))
        let suffix = String(format: "%06X", hash % 0xFFFFFF)
        return "NT-\(suffix)"
    }
}
