import Foundation

/// Bộ định dạng ngày, giờ và thứ tiếng Việt chuẩn cho NgọcTime.
enum DateFormatters {
    private static let viLocale = Locale(identifier: "vi_VN")
    private static let enPosix = Locale(identifier: "en_US_POSIX")

    static func formattedTime(_ date: Date, showSeconds: Bool, use24Hour: Bool) -> String {
        let formatter = DateFormatter()
        formatter.locale = use24Hour ? enPosix : viLocale
        if use24Hour {
            formatter.dateFormat = showSeconds ? "HH:mm:ss" : "HH:mm"
        } else {
            formatter.dateFormat = showSeconds ? "hh:mm:ss a" : "hh:mm a"
        }
        return formatter.string(from: date)
    }

    static func formattedDate(_ date: Date, includeWeekday: Bool) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = viLocale
        dateFormatter.dateFormat = "dd/MM/yyyy"
        let datePart = dateFormatter.string(from: date)
        if !includeWeekday {
            return datePart
        }
        return "\(vietnameseWeekday(date)), \(datePart)"
    }

    static func vietnameseWeekday(_ date: Date) -> String {
        let weekday = Calendar.current.component(.weekday, from: date)
        switch weekday {
        case 1: return "Chủ Nhật"
        case 2: return "Thứ Hai"
        case 3: return "Thứ Ba"
        case 4: return "Thứ Tư"
        case 5: return "Thứ Năm"
        case 6: return "Thứ Sáu"
        case 7: return "Thứ Bảy"
        default: return ""
        }
    }

    static func formattedDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    /// Đọc chuỗi ngày giờ EXIF chuẩn "yyyy:MM:dd HH:mm:ss".
    static func parseExifDate(_ exifString: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = enPosix
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: exifString)
    }
}
