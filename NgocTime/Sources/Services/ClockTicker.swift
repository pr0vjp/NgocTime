import Foundation
import Combine

/// Đồng hồ đếm từng giây tách riêng khỏi AppState để không làm các màn hình khác (Album, Sửa dấu...) bị vẽ lại & nháy liên tục.
@MainActor
final class ClockTicker: ObservableObject {
    @Published var now: Date = Date()
    private var timer: Timer?

    func start() {
        guard timer == nil else { return }
        now = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.now = Date()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    deinit {
        timer?.invalidate()
    }
}
