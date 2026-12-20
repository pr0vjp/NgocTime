import Foundation

struct WeatherInfo: Equatable {
    let temperatureC: Double
    let humidity: Int
    let conditionText: String
    let symbol: String
    let fetchedAt: Date

    var formattedSummary: String {
        "\(symbol) \(Int(temperatureC.rounded()))°C • \(conditionText) • \(humidity)%"
    }
}

/// Lấy dữ liệu thời tiết thực tế miễn phí từ Open-Meteo (không cần API key), cache 15 phút.
final class WeatherService {
    static let shared = WeatherService()

    private struct CacheEntry {
        let info: WeatherInfo
        let date: Date
    }

    private struct OpenMeteoResponse: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double
            let relative_humidity_2m: Int
            let weather_code: Int
        }
        let current: Current
    }

    private var cache: [String: CacheEntry] = [:]
    private let lock = NSLock()
    private var inFlightKeys = Set<String>()

    private init() {}

    private func cacheKey(lat: Double, lon: Double) -> String {
        String(format: "%.2f_%.2f", lat, lon)
    }

    func fetchWeatherIfNeeded(
        latitude: Double,
        longitude: Double,
        completion: @escaping (WeatherInfo?) -> Void
    ) {
        let key = cacheKey(lat: latitude, lon: longitude)
        lock.lock()
        if let entry = cache[key], Date().timeIntervalSince(entry.date) < 900 {
            lock.unlock()
            completion(entry.info)
            return
        }
        if inFlightKeys.contains(key) {
            lock.unlock()
            return
        }
        inFlightKeys.insert(key)
        lock.unlock()

        let urlStr = String(
            format: "https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f&current=temperature_2m,relative_humidity_2m,weather_code&timezone=auto",
            latitude, longitude
        )
        guard let url = URL(string: urlStr) else {
            finishInFlight(key: key)
            completion(nil)
            return
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 8.0

        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            defer { self?.finishInFlight(key: key) }
            guard let data = data,
                  let decoded = try? JSONDecoder().decode(OpenMeteoResponse.self, from: data) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            let mapped = Self.mapWmoCode(decoded.current.weather_code)
            let info = WeatherInfo(
                temperatureC: decoded.current.temperature_2m,
                humidity: decoded.current.relative_humidity_2m,
                conditionText: mapped.text,
                symbol: mapped.symbol,
                fetchedAt: Date()
            )
            self?.lock.lock()
            self?.cache[key] = CacheEntry(info: info, date: Date())
            self?.lock.unlock()
            DispatchQueue.main.async { completion(info) }
        }.resume()
    }

    private func finishInFlight(key: String) {
        lock.lock()
        inFlightKeys.remove(key)
        lock.unlock()
    }

    static func symbol(for conditionText: String) -> String {
        let lower = conditionText.lowercased()
        if lower.contains("giông") || lower.contains("sấm") { return "⛈️" }
        if lower.contains("mưa nhẹ") || lower.contains("phùn") { return "🌦️" }
        if lower.contains("mưa") { return "🌧️" }
        if lower.contains("sương") { return "🌫️" }
        if lower.contains("nhiều mây") { return "☁️" }
        if lower.contains("ít mây") || lower.contains("quang") { return "⛅" }
        return "☀️"
    }

    static func mapWmoCode(_ code: Int) -> (symbol: String, text: String) {
        switch code {
        case 0: return ("☀️", "Trời nắng")
        case 1, 2: return ("⛅", "Ít mây")
        case 3: return ("☁️", "Nhiều mây")
        case 45, 48: return ("🌫️", "Sương mù")
        case 51, 53, 55, 56, 57: return ("🌦️", "Mưa phùn")
        case 61, 63, 66, 80, 81: return ("🌧️", "Có mưa")
        case 65, 67, 82: return ("🌧️", "Mưa to")
        case 95, 96, 99: return ("⛈️", "Mưa giông")
        default: return ("🌤️", "Có nắng nhẹ")
        }
    }
}
