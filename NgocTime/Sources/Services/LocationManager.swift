import Foundation
import CoreLocation
import Combine

/// Quản lý GPS, la bàn (heading) và dịch ngược địa chỉ tiếng Việt — có lọc nhiễu & tạm dừng để tránh làm nháy giao diện.
final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var currentLocation: CLLocation?
    @Published var currentAddress: String = "Đang dò vị trí GPS..."
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var isResolvingAddress: Bool = false
    @Published var headingDegrees: Double?

    private let manager = CLLocationManager()
    private var lastGeocodedLocation: CLLocation?
    private var lastGeocodeDate: Date = .distantPast
    private var lastHeadingUpdate: Date = .distantPast
    private var lastPublishedHeading: Double?
    private var isPaused: Bool = false
    private var isHeadingNeeded: Bool = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 10
        manager.headingFilter = 5
        authorizationStatus = manager.authorizationStatus
    }

    func requestAndStart() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            if !isPaused {
                manager.startUpdatingLocation()
                if isHeadingNeeded && CLLocationManager.headingAvailable() {
                    manager.startUpdatingHeading()
                }
            }
        case .denied, .restricted:
            currentAddress = "Chưa cấp quyền vị trí (Cài đặt → NgọcTime)"
        @unknown default:
            break
        }
    }

    /// Bật/tắt cảm biến la bàn chỉ khi người dùng thật sự hiển thị la bàn hoặc chọn mẫu La bàn.
    func setHeadingNeeded(_ needed: Bool) {
        isHeadingNeeded = needed
        guard CLLocationManager.headingAvailable() else { return }
        if needed && !isPaused {
            manager.startUpdatingHeading()
        } else {
            manager.stopUpdatingHeading()
        }
    }

    /// Tạm dừng bắn cập nhật GPS/La bàn khi đang mở màn hình Sửa dấu / Chọn Logo / Album để giao diện tĩnh hoàn toàn, không nháy.
    func setPaused(_ paused: Bool) {
        guard isPaused != paused else { return }
        isPaused = paused
        if paused {
            manager.stopUpdatingLocation()
            manager.stopUpdatingHeading()
        } else {
            let status = manager.authorizationStatus
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                manager.startUpdatingLocation()
                if isHeadingNeeded && CLLocationManager.headingAvailable() {
                    manager.startUpdatingHeading()
                }
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.authorizationStatus = manager.authorizationStatus
            if manager.authorizationStatus == .authorizedWhenInUse ||
               manager.authorizationStatus == .authorizedAlways {
                if !self.isPaused {
                    manager.startUpdatingLocation()
                    if self.isHeadingNeeded && CLLocationManager.headingAvailable() {
                        manager.startUpdatingHeading()
                    }
                }
            } else if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
                self.currentAddress = "Chưa cấp quyền vị trí (bật thủ công hoặc trong Cài đặt)"
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard !isPaused, isHeadingNeeded, newHeading.headingAccuracy >= 0 else { return }
        let now = Date()
        if now.timeIntervalSince(lastHeadingUpdate) < 1.0 { return }
        let raw = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        if let prev = lastPublishedHeading {
            let diff = abs(raw - prev)
            let wrappedDiff = min(diff, 360 - diff)
            if wrappedDiff < 5.0 { return }
        }
        lastHeadingUpdate = now
        lastPublishedHeading = raw
        DispatchQueue.main.async {
            self.headingDegrees = raw
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard !isPaused, let location = locations.last else { return }

        // Chỉ cập nhật UI khi chưa có vị trí hoặc di chuyển >= 8m để tránh spam redraw mỗi giây
        let movedFromCurrent = currentLocation.map { location.distance(from: $0) } ?? .greatestFiniteMagnitude
        if currentLocation == nil || movedFromCurrent >= 8.0 {
            DispatchQueue.main.async {
                self.currentLocation = location
            }
        }

        let now = Date()
        let elapsed = now.timeIntervalSince(lastGeocodeDate)
        let moved = lastGeocodedLocation.map { location.distance(from: $0) } ?? .greatestFiniteMagnitude

        if elapsed >= 4.0 && (moved >= 15 || lastGeocodedLocation == nil) {
            lastGeocodeDate = now
            lastGeocodedLocation = location
            reverseGeocode(coordinate: location.coordinate) { [weak self] address in
                DispatchQueue.main.async {
                    if !address.isEmpty && self?.currentAddress != address {
                        self?.currentAddress = address
                    }
                }
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        DispatchQueue.main.async {
            if self.currentLocation == nil {
                self.currentAddress = "Không lấy được tín hiệu GPS"
            }
        }
    }

    func reverseGeocode(coordinate: CLLocationCoordinate2D, completion: @escaping (String) -> Void) {
        let loc = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let oneShotGeocoder = CLGeocoder()
        DispatchQueue.main.async {
            self.isResolvingAddress = true
        }
        oneShotGeocoder.reverseGeocodeLocation(loc, preferredLocale: Locale(identifier: "vi_VN")) { [weak self] placemarks, _ in
            DispatchQueue.main.async {
                self?.isResolvingAddress = false
            }
            guard let place = placemarks?.first else {
                completion(String(format: "%.5f, %.5f", coordinate.latitude, coordinate.longitude))
                return
            }
            let formatted = Self.formatPlacemark(place)
            completion(formatted.isEmpty ? String(format: "%.5f, %.5f", coordinate.latitude, coordinate.longitude) : formatted)
        }
    }

    static func formatPlacemark(_ place: CLPlacemark) -> String {
        var streetParts: [String] = []
        if let subThoroughfare = place.subThoroughfare, !subThoroughfare.isEmpty {
            streetParts.append(subThoroughfare)
        }
        if let thoroughfare = place.thoroughfare, !thoroughfare.isEmpty {
            streetParts.append(thoroughfare)
        }
        let street = streetParts.joined(separator: " ")

        var parts: [String] = []
        if !street.isEmpty {
            parts.append(street)
        } else if let name = place.name, !name.isEmpty {
            parts.append(name)
        }
        if let subLocality = place.subLocality, !subLocality.isEmpty, !parts.contains(subLocality) {
            parts.append(subLocality)
        }
        if let locality = place.locality, !locality.isEmpty, !parts.contains(locality) {
            parts.append(locality)
        }
        if let adminArea = place.administrativeArea, !adminArea.isEmpty, !parts.contains(adminArea) {
            parts.append(adminArea)
        }
        if let country = place.country, !country.isEmpty, parts.count < 3 {
            parts.append(country)
        }
        return parts.joined(separator: ", ")
    }
}
