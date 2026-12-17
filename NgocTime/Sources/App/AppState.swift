import Foundation
import SwiftUI
import UIKit
import CoreLocation
import Combine

/// Trạng thái trung tâm của ứng dụng NgọcTime, tự động lưu cấu hình và đồng bộ đồng hồ/bản đồ.
@MainActor
final class AppState: ObservableObject {
    @Published var config: WatermarkConfig {
        didSet { persistConfig() }
    }
    @Published var captureSettings: CaptureSettings {
        didSet { persistCaptureSettings() }
    }
    @Published var now: Date = Date()
    @Published var mapSnapshot: UIImage?
    @Published var recentItems: [RecentMediaItem] = []
    @Published var statusBannerMessage: String?
    @Published var isProcessingMedia: Bool = false
    @Published var processingLabel: String = ""

    private let configKey = "ngoctime.watermark.config.v1"
    private let settingsKey = "ngoctime.capture.settings.v1"
    private var clockTimer: Timer?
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

        startClock()
    }

    deinit {
        clockTimer?.invalidate()
    }

    private func startClock() {
        clockTimer?.invalidate()
        clockTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.now = Date()
            }
        }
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
        guard let data = config.customLogoData else {
            cachedLogoDataHash = nil
            cachedLogoImage = nil
            return nil
        }
        let hash = data.hashValue
        if hash != cachedLogoDataHash {
            cachedLogoDataHash = hash
            cachedLogoImage = UIImage(data: data)
        }
        return cachedLogoImage
    }

    /// Tạo dữ liệu StampData tại thời điểm hiện tại dựa theo GPS thật hoặc chỉnh tay.
    func makeCurrentStampData(locationManager: LocationManager, at overrideDate: Date? = nil) -> StampData {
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
            mapSnapshot: cachedMap,
            customLogo: customLogoImage,
            verificationCode: StampData.makeVerificationCode(from: effectiveDate, lat: lat, lon: lon)
        )
    }

    func refreshMiniMapIfNeeded(locationManager: LocationManager) {
        guard config.showMiniMap else { return }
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

        if let cached = MapSnapshotService.shared.cachedSnapshot(latitude: lat, longitude: lon, hybrid: config.mapHybridStyle) {
            if mapSnapshot !== cached {
                mapSnapshot = cached
            }
            return
        }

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

    func showToast(_ message: String) {
        statusBannerMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
            if self?.statusBannerMessage == message {
                self?.statusBannerMessage = nil
            }
        }
    }

    func addRecentPhoto(_ image: UIImage) {
        let thumb = makeThumbnail(from: image)
        recentItems.insert(RecentMediaItem(createdAt: Date(), kind: .photo(image), thumbnail: thumb), at: 0)
        if recentItems.count > 20 {
            recentItems.removeLast(recentItems.count - 20)
        }
    }

    func addRecentVideo(_ url: URL, thumbnail: UIImage) {
        recentItems.insert(RecentMediaItem(createdAt: Date(), kind: .video(url), thumbnail: thumbnail), at: 0)
        if recentItems.count > 20 {
            recentItems.removeLast(recentItems.count - 20)
        }
    }

    func resetAllSettings() {
        config = WatermarkConfig()
        captureSettings = CaptureSettings()
        showToast("Đã khôi phục cài đặt mặc định")
    }

    private func makeThumbnail(from image: UIImage) -> UIImage {
        let size = CGSize(width: 140, height: 140)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            let aspect = max(size.width / max(1, image.size.width), size.height / max(1, image.size.height))
            let drawSize = CGSize(width: image.size.width * aspect, height: image.size.height * aspect)
            let origin = CGPoint(x: (size.width - drawSize.width) / 2, y: (size.height - drawSize.height) / 2)
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }
}
