import SwiftUI

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

final class SettingsStore: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var appearance: Appearance {
        didSet { defaults.set(appearance.rawValue, forKey: "appearance") }
    }
    @Published var defaultFps: Int {
        didSet { defaults.set(defaultFps, forKey: "defaultFps") }
    }
    @Published var defaultWidth: Int {
        didSet { defaults.set(defaultWidth, forKey: "defaultWidth") }
    }

    init() {
        defaults.register(defaults: [
            "defaultFps": 12,
            "defaultWidth": 480
        ])
        appearance = Appearance(rawValue: defaults.string(forKey: "appearance") ?? "system") ?? .system
        defaultFps = defaults.integer(forKey: "defaultFps")
        defaultWidth = defaults.integer(forKey: "defaultWidth")
    }

    func reset() {
        appearance = .system
        defaultFps = 12
        defaultWidth = 480
    }
}
