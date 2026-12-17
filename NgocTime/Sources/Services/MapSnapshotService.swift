import UIKit
import MapKit
import CoreLocation

/// Tạo và lưu cache ảnh bản đồ mini có ghim đỏ tại tâm tọa độ.
final class MapSnapshotService {
    static let shared = MapSnapshotService()

    private let cache = NSCache<NSString, UIImage>()
    private var inFlightKeys = Set<String>()
    private let lock = NSLock()

    private init() {
        cache.countLimit = 40
    }

    private func cacheKey(latitude: Double, longitude: Double, hybrid: Bool) -> String {
        String(format: "%.4f_%.4f_%d", latitude, longitude, hybrid ? 1 : 0)
    }

    func cachedSnapshot(latitude: Double, longitude: Double, hybrid: Bool) -> UIImage? {
        let key = cacheKey(latitude: latitude, longitude: longitude, hybrid: hybrid) as NSString
        return cache.object(forKey: key)
    }

    func loadSnapshotIfNeeded(
        latitude: Double,
        longitude: Double,
        hybrid: Bool,
        completion: ((UIImage?) -> Void)? = nil
    ) {
        let keyStr = cacheKey(latitude: latitude, longitude: longitude, hybrid: hybrid)
        let key = keyStr as NSString

        if let existing = cache.object(forKey: key) {
            completion?(existing)
            return
        }

        lock.lock()
        let alreadyLoading = inFlightKeys.contains(keyStr)
        if !alreadyLoading {
            inFlightKeys.insert(keyStr)
        }
        lock.unlock()

        if alreadyLoading {
            return
        }

        let options = MKMapSnapshotter.Options()
        let center = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        options.region = MKCoordinateRegion(
            center: center,
            latitudinalMeters: 420,
            longitudinalMeters: 420
        )
        options.size = CGSize(width: 220, height: 220)
        options.scale = 2.0
        options.mapType = hybrid ? .hybrid : .standard
        options.showsBuildings = true

        let snapshotter = MKMapSnapshotter(options: options)
        snapshotter.start(with: DispatchQueue.global(qos: .userInitiated)) { [weak self] snapshot, _ in
            defer {
                self?.lock.lock()
                self?.inFlightKeys.remove(keyStr)
                self?.lock.unlock()
            }

            guard let snapshot = snapshot else {
                DispatchQueue.main.async { completion?(nil) }
                return
            }

            let rendered = Self.drawCenterPin(on: snapshot, coordinate: center)
            self?.cache.setObject(rendered, forKey: key)
            DispatchQueue.main.async {
                completion?(rendered)
            }
        }
    }

    /// Tải bản đồ mini bất đồng bộ dùng trước khi đóng dấu ảnh/video xuất.
    func fetchSnapshot(latitude: Double, longitude: Double, hybrid: Bool) async -> UIImage? {
        if let cached = cachedSnapshot(latitude: latitude, longitude: longitude, hybrid: hybrid) {
            return cached
        }
        return await withCheckedContinuation { continuation in
            var resumed = false
            loadSnapshotIfNeeded(latitude: latitude, longitude: longitude, hybrid: hybrid) { image in
                if !resumed {
                    resumed = true
                    continuation.resume(returning: image)
                }
            }
            // Tránh treo vô hạn nếu thiết bị mất mạng
            DispatchQueue.global().asyncAfter(deadline: .now() + 2.5) {
                if !resumed {
                    resumed = true
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private static func drawCenterPin(on snapshot: MKMapSnapshotter.Snapshot, coordinate: CLLocationCoordinate2D) -> UIImage {
        let base = snapshot.image
        let renderer = UIGraphicsImageRenderer(size: base.size)
        return renderer.image { ctx in
            base.draw(at: .zero)
            let point = snapshot.point(for: coordinate)
            let cg = ctx.cgContext

            // Vòng halo đỏ mờ xung quanh vị trí
            cg.setFillColor(UIColor.systemRed.withAlphaComponent(0.24).cgColor)
            cg.fillEllipse(in: CGRect(x: point.x - 16, y: point.y - 16, width: 32, height: 32))

            // Viền trắng & chấm đỏ trung tâm
            cg.setFillColor(UIColor.white.cgColor)
            cg.fillEllipse(in: CGRect(x: point.x - 8, y: point.y - 8, width: 16, height: 16))
            cg.setFillColor(UIColor(red: 0.92, green: 0.18, blue: 0.22, alpha: 1.0).cgColor)
            cg.fillEllipse(in: CGRect(x: point.x - 5.5, y: point.y - 5.5, width: 11, height: 11))
        }
    }
}
