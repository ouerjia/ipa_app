import SwiftUI

struct Profile: Codable, Identifiable, Hashable {
    var address: String
    var name: String
    var note: String
    var favorite: Bool
    var kind: String
    var updatedAt: Date

    var id: String { address }

    var title: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未命名设备" : trimmed
    }
}

final class ProfileStore: ObservableObject {
    @Published private(set) var items: [Profile] = []
    private let key = "toolbox.profiles.v1"

    init() { load() }

    private func sort() {
        items.sort { a, b in
            if a.favorite != b.favorite { return a.favorite }
            return a.updatedAt > b.updatedAt
        }
    }

    func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([Profile].self, from: data) else {
            items = []
            return
        }
        items = list
        sort()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func profile(for address: String) -> Profile? {
        items.first { $0.address == address }
    }

    func isFavorite(_ address: String) -> Bool {
        profile(for: address)?.favorite == true
    }

    func save(address: String, name: String, note: String, kind: String) {
        let favorite = profile(for: address)?.favorite ?? false
        upsert(Profile(address: address, name: name, note: note,
                       favorite: favorite, kind: kind, updatedAt: Date()))
    }

    func toggleFavorite(_ address: String) {
        if var p = profile(for: address) {
            p.favorite.toggle()
            p.updatedAt = Date()
            upsert(p)
        } else {
            upsert(Profile(address: address, name: "", note: "",
                           favorite: true, kind: "unknown", updatedAt: Date()))
        }
    }

    private func upsert(_ profile: Profile) {
        if let idx = items.firstIndex(where: { $0.address == profile.address }) {
            items[idx] = profile
        } else {
            items.append(profile)
        }
        sort()
        persist()
    }

    func remove(_ address: String) {
        items.removeAll { $0.address == address }
        persist()
    }

    func clear() {
        items = []
        persist()
    }

    func exportJSON() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(items) else { return "[]" }
        return String(data: data, encoding: .utf8) ?? "[]"
    }
}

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
    @Published var sortBySignal: Bool {
        didSet { defaults.set(sortBySignal, forKey: "sortBySignal") }
    }
    @Published var hideUnnamed: Bool {
        didSet { defaults.set(hideUnnamed, forKey: "hideUnnamed") }
    }
    @Published var pinFavorites: Bool {
        didSet { defaults.set(pinFavorites, forKey: "pinFavorites") }
    }
    @Published var showDistance: Bool {
        didSet { defaults.set(showDistance, forKey: "showDistance") }
    }
    @Published var defaultFps: Int {
        didSet { defaults.set(defaultFps, forKey: "defaultFps") }
    }
    @Published var defaultWidth: Int {
        didSet { defaults.set(defaultWidth, forKey: "defaultWidth") }
    }

    init() {
        defaults.register(defaults: [
            "sortBySignal": true,
            "hideUnnamed": false,
            "pinFavorites": true,
            "showDistance": true,
            "defaultFps": 12,
            "defaultWidth": 480
        ])
        appearance = Appearance(rawValue: defaults.string(forKey: "appearance") ?? "system") ?? .system
        sortBySignal = defaults.bool(forKey: "sortBySignal")
        hideUnnamed = defaults.bool(forKey: "hideUnnamed")
        pinFavorites = defaults.bool(forKey: "pinFavorites")
        showDistance = defaults.bool(forKey: "showDistance")
        defaultFps = defaults.integer(forKey: "defaultFps")
        defaultWidth = defaults.integer(forKey: "defaultWidth")
    }

    func reset() {
        appearance = .system
        sortBySignal = true
        hideUnnamed = false
        pinFavorites = true
        showDistance = true
        defaultFps = 12
        defaultWidth = 480
    }
}
