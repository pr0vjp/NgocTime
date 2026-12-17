import SwiftUI

@main
struct NgocTimeApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var locationManager = LocationManager()

    var body: some Scene {
        WindowGroup {
            MainCameraView()
                .environmentObject(appState)
                .environmentObject(locationManager)
                .preferredColorScheme(.dark)
        }
    }
}
