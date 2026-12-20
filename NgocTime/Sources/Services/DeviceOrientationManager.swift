import Foundation
import CoreMotion
import AVFoundation
import Combine

/// 4 hướng cầm máy iPhone dùng để tự động xoay dấu ngày giờ, logo, icon và ảnh/video xuất.
enum DeviceCaptureOrientation: Equatable {
    case portrait
    case landscapeLeft      // Đỉnh máy xoay sang trái (nút nguồn/âm lượng hướng lên/xuống)
    case landscapeRight     // Đỉnh máy xoay sang phải
    case portraitUpsideDown // Cầm ngược máy

    /// Góc xoay SwiftUI (độ) để dấu ngày giờ và logo luôn đứng thẳng theo mắt người nhìn.
    var uiRotationDegrees: Double {
        switch self {
        case .portrait: return 0
        case .landscapeLeft: return 90
        case .landscapeRight: return -90
        case .portraitUpsideDown: return 180
        }
    }

    /// Hướng tương ứng trên AVCaptureConnection (AVFoundation đặt tên ngược với UIDeviceOrientation).
    var captureVideoOrientation: AVCaptureVideoOrientation {
        switch self {
        case .portrait: return .portrait
        case .landscapeLeft: return .landscapeRight
        case .landscapeRight: return .landscapeLeft
        case .portraitUpsideDown: return .portraitUpsideDown
        }
    }

    var isLandscape: Bool {
        self == .landscapeLeft || self == .landscapeRight
    }
}

/// Theo dõi cảm biến gia tốc CoreMotion để tự động xoay dấu ngay cả khi người dùng đang bật Khóa xoay màn hình.
final class DeviceOrientationManager: ObservableObject {
    @Published var orientation: DeviceCaptureOrientation = .portrait

    private let motionManager = CMMotionManager()
    private let queue = OperationQueue()

    init() {
        queue.name = "com.ngoctime.motion"
        queue.maxConcurrentOperationCount = 1
    }

    func start() {
        guard motionManager.isAccelerometerAvailable, !motionManager.isAccelerometerActive else { return }
        motionManager.accelerometerUpdateInterval = 0.2
        motionManager.startAccelerometerUpdates(to: queue) { [weak self] data, _ in
            guard let self = self, let accel = data?.acceleration else { return }
            // Bỏ qua khi máy đặt gần như nằm phẳng để tránh nhảy hướng ngẫu nhiên
            if abs(accel.z) > 0.85 {
                return
            }

            let next = Self.resolveOrientation(x: accel.x, y: accel.y, current: self.orientation)
            if next != self.orientation {
                DispatchQueue.main.async {
                    self.orientation = next
                }
            }
        }
    }

    func stop() {
        if motionManager.isAccelerometerActive {
            motionManager.stopAccelerometerUpdates()
        }
    }

    /// Tính hướng cầm máy có ngưỡng trễ (hysteresis) để không bị rung lắc ở góc nghiêng ~45°.
    private static func resolveOrientation(x: Double, y: Double, current: DeviceCaptureOrientation) -> DeviceCaptureOrientation {
        let enterThreshold = 0.62
        if x < -enterThreshold && abs(x) > abs(y) + 0.15 {
            return .landscapeLeft
        } else if x > enterThreshold && abs(x) > abs(y) + 0.15 {
            return .landscapeRight
        } else if y < -enterThreshold && abs(y) > abs(x) + 0.15 {
            return .portrait
        } else if y > 0.68 && abs(y) > abs(x) + 0.15 {
            return .portraitUpsideDown
        }
        return current
    }
}
