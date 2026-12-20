import Foundation
import CoreLocation
import Combine

/// Quản lý GPS, la bàn (heading) và chuyển đổi tọa độ sang địa chỉ tiếng Việt có chống spam API.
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

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5
        manager.headingFilter = 3
        authorizationStatus = manager.authorizationStatus
    }

    func requestAndStart() {
        if CLLocationManager.headingAvailable() {
            manager.startUpdatingHeading()
        }
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.startUpdatingLocation()
        case .denied, .restricted:
            currentAddress = "Chưa cấp quyền vị trí (Cài đặt → NgọcTime)"
        @unknown default:
            break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.authorizationStatus = manager.authorizationStatus
            if manager.authorizationStatus == .authorizedWhenInUse ||
               manager.authorizationStatus == .authorizedAlways {
                manager.startUpdatingLocation()
                if CLLocationManager.headingAvailable() {
                    manager.startUpdatingHeading()
                }
            } else if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
                self.currentAddress = "Chưa cấp quyền vị trí (bật thủ công hoặc trong Cài đặt)"
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard newHeading.headingAccuracy >= 0 else { return }
        let now = Date()
        if now.timeIntervalSince(lastHeadingUpdate) < 0.25 { return }
        lastHeadingUpdate = now
        let raw = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        DispatchQueue.main.async {
            self.headingDegrees = raw
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        DispatchQueue.main.async {
            self.currentLocation = location
        }

        let now = Date()
        let elapsed = now.timeIntervalSince(lastGeocodeDate)
        let moved = lastGeocodedLocation.map { location.distance(from: $0) } ?? .greatestFiniteMagnitude

        // Throttle tối thiểu 3.5 giây hoặc di chuyển >= 15 mét để tránh giới hạn Apple Geocoder.
        if elapsed >= 3.5 && (moved >= 15 || lastGeocodedLocation == nil) {
            lastGeocodeDate = now
            lastGeocodedLocation = location
            reverseGeocode(coordinate: location.coordinate) { [weak self] address in
                DispatchQueue.main.async {
                    if !address.isEmpty {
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

    /// Chuyển đổi tọa độ bất kỳ thành địa chỉ tiếng Việt dễ đọc.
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
