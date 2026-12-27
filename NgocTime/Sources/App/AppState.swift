import Foundation
import SwiftUI
import UIKit
import CoreLocation
import Combine

/// Trạng thái trung tâm của NgọcTime v2.4 (đã tách đồng hồ live sang ClockTicker để tránh làm nháy Album/Sheets).
@MainActor
final class AppState: ObservableObject {
    @Published var config: WatermarkConfig {
        didSet { persistConfig() }
    }
    @Published var captureSettings: CaptureSettings {
        didSet { persistCaptureSettings() }
    }
    @Published var mapSnapshot: UIImage?
    @Published var currentWeather: WeatherInfo?
    @Published var albumRecords: [AlbumMediaRecord] = []
    @Published var statusBannerMessage: String?
    @Published var isProcessingMedia: Bool = false
    @Published var processingLabel: String = ""

    private let configKey = "ngoctime.watermark.config.v1"
    private let settingsKey = "ngoctime.capture.settings.v1"
    private var cachedLogoDataHash: Int?
    private var cachedLogoImage: UIImage?

    init() {
        if let data = UserDefaults.standard.data(forKey: "ngoctime.watermark.config.v1"),
           let decoded = try? JSONDecoder().decode(WatermarkConfig.self, from: data) {
            self.config = decoded
        } else {
            self.config = WatermarkConfig()
        }

        if let data = UserDefaults.standard.data(forKey: "ngoctime.capture.settings.v1"),
           let decoded = try? JSONDecoder().decode(CaptureSettings.self, from: data) {
            self.captureSettings = decoded
        } else {
            self.captureSettings = CaptureSettings()
        }

        self.albumRecords = MediaStorageService.loadRecords()
    }

    private func persistConfig() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: configKey)
        }
    }

    private func persistCaptureSettings() {
        if let data = try? JSONEncoder().encode(captureSettings) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }

    var customLogoImage: UIImage? {
        switch config.logoMode {
        case .off:
            return nil
        case .builtIn:
            return UIImage(named: "BrandLogo")
        case .custom:
            guard let data = config.customLogoData else {
                return UIImage(named: "BrandLogo")
            }
            let hash = data.hashValue
            if hash != cachedLogoDataHash {
                cachedLogoDataHash = hash
                cachedLogoImage = UIImage(data: data)
            }
            return cachedLogoImage
        }
    }

    /// Xử lý ảnh logo tải lên: thu nhỏ tối đa 512px và LƯU DẠNG PNG để giữ nguyên 100% nền trong suốt.
    func setCustomLogo(from rawData: Data) -> Bool {
        guard let original = UIImage(data: rawData) else { return false }
        let up = WatermarkRenderer.normalizedUpImage(original)
        let maxSide: CGFloat = 512
        let resized: UIImage
        if max(up.size.width, up.size.height) > maxSide {
            let ratio = maxSide / max(up.size.width, up.size.height)
            let newSize = CGSize(width: up.size.width * ratio, height: up.size.height * ratio)
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 1.0
            fmt.opaque = false
            resized = UIGraphicsImageRenderer(size: newSize, format: fmt).image { _ in
                up.draw(in: CGRect(origin: .zero, size: newSize))
            }
        } else {
            resized = up
        }
        guard let png = resized.pngData() else { return false }
        config.customLogoData = png
        config.logoMode = .custom
        return true
    }

    /// Tạo dữ liệu StampData tại thời điểm `now` dựa theo GPS/thời tiết/la bàn thật hoặc chỉnh tay.
    func makeCurrentStampData(locationManager: LocationManager, now: Date = Date(), at overrideDate: Date? = nil) -> StampData {
        let effectiveDate = overrideDate ?? config.effectiveDate(now: now)

        let address: String
        let lat: Double
        let lon: Double
        let alt: Double
        let hasValidLocation: Bool

        if config.useManualLocation {
            address = config.manualAddress
            lat = config.manualLatitude
            lon = config.manualLongitude
            alt = config.manualAltitude
            hasValidLocation = true
        } else if let loc = locationManager.currentLocation {
            address = locationManager.currentAddress
            lat = loc.coordinate.latitude
            lon = loc.coordinate.longitude
            alt = loc.altitude
            hasValidLocation = true
        } else {
            address = locationManager.currentAddress
            lat = 0
            lon = 0
            alt = 0
            hasValidLocation = false
        }

        let heading: Double? = config.useManualHeading
            ? config.manualHeadingDegrees
            : locationManager.headingDegrees

        let weatherText: String?
        let tempC: Double?
        let symbol: String?
        if config.useManualWeather {
            let sym = WeatherService.symbol(for: config.manualWeatherCondition)
            weatherText = "\(sym) \(Int(config.manualTemperatureC.rounded()))°C • \(config.manualWeatherCondition) • \(config.manualHumidity)%"
            tempC = config.manualTemperatureC
            symbol = sym
        } else if let w = currentWeather {
            weatherText = w.formattedSummary
            tempC = w.temperatureC
            symbol = w.symbol
        } else {
            weatherText = nil
            tempC = nil
            symbol = nil
        }

        let cachedMap = hasValidLocation
            ? (MapSnapshotService.shared.cachedSnapshot(latitude: lat, longitude: lon, hybrid: config.mapHybridStyle) ?? mapSnapshot)
            : nil

        return StampData(
            date: effectiveDate,
            address: address,
            latitude: lat,
            longitude: lon,
            altitude: alt,
            hasValidLocation: hasValidLocation,
            headingDegrees: heading,
            weatherText: weatherText,
            temperatureC: tempC,
            weatherSymbol: symbol,
            mapSnapshot: cachedMap,
            customLogo: customLogoImage,
            verificationCode: StampData.makeVerificationCode(from: effectiveDate, lat: lat, lon: lon)
        )
    }

    func refreshMiniMapAndWeatherIfNeeded(locationManager: LocationManager) {
        let lat: Double
        let lon: Double
        if config.useManualLocation {
            lat = config.manualLatitude
            lon = config.manualLongitude
        } else if let loc = locationManager.currentLocation {
            lat = loc.coordinate.latitude
            lon = loc.coordinate.longitude
        } else {
            return
        }

        if config.showMiniMap {
            if let cached = MapSnapshotService.shared.cachedSnapshot(latitude: lat, longitude: lon, hybrid: config.mapHybridStyle) {
                if mapSnapshot !== cached {
                    mapSnapshot = cached
                }
            } else {
                MapSnapshotService.shared.loadSnapshotIfNeeded(
                    latitude: lat,
                    longitude: lon,
                    hybrid: config.mapHybridStyle
                ) { [weak self] image in
                    if let image = image {
                        self?.mapSnapshot = image
                    }
                }
            }
        }

        if config.showWeather && !config.useManualWeather {
            WeatherService.shared.fetchWeatherIfNeeded(latitude: lat, longitude: lon) { [weak self] info in
                if let info = info {
                    self?.currentWeather = info
                }
            }
        }
    }

    func showToast(_ message: String) {
        statusBannerMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
            if self?.statusBannerMessage == message {
                self?.statusBannerMessage = nil
            }
        }
    }

    func savePhotoToAlbum(_ image: UIImage, address: String) {
        if let rec = MediaStorageService.savePhoto(
            image,
            address: address,
            templateName: config.template.displayName,
            note: config.note
        ) {
            albumRecords.insert(rec, at: 0)
            MediaStorageService.saveRecords(albumRecords)
        }
    }

    func saveVideoToAlbum(tempURL: URL, thumbnail: UIImage, durationSeconds: Double, address: String) {
        if let rec = MediaStorageService.saveVideo(
            from: tempURL,
            thumbnail: thumbnail,
            durationSeconds: durationSeconds,
            address: address,
            templateName: config.template.displayName,
            note: config.note
        ) {
            albumRecords.insert(rec, at: 0)
            MediaStorageService.saveRecords(albumRecords)
        }
    }

    func deleteAlbumRecords(ids: Set<UUID>) {
        let toDelete = albumRecords.filter { ids.contains($0.id) }
        for rec in toDelete {
            MediaStorageService.deleteRecord(rec)
        }
        albumRecords.removeAll { ids.contains($0.id) }
        MediaStorageService.saveRecords(albumRecords)
    }

    var latestThumbnail: UIImage? {
        guard let first = albumRecords.first else { return nil }
        return MediaStorageService.loadThumbnail(for: first.thumbnailFilename)
    }

    func resetAllSettings() {
        config = WatermarkConfig()
        captureSettings = CaptureSettings()
        showToast("Đã khôi phục cài đặt mặc định")
    }
}
