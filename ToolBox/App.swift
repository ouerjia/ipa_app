import SwiftUI

@main
struct ToolBoxApp: App {
    @StateObject private var profiles = ProfileStore()
    @StateObject private var settings = SettingsStore()
    @StateObject private var ble = BleScanner()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(profiles)
                .environmentObject(settings)
                .environmentObject(ble)
                .tint(T.accent)
                .preferredColorScheme(settings.appearance.colorScheme)
        }
    }
}

struct RootView: View {
    var body: some View {
        NavigationStack {
            HomeView()
        }
    }
}
