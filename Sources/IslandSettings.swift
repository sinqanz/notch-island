import AppKit
import Combine

enum IslandPreset: String, CaseIterable, Identifiable {
    case notch, wide, medium, large

    var id: String { rawValue }

    var title: String {
        switch self {
        case .notch: return "Real Notch"
        case .wide: return "Wide"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }

    /// Values relative to the screen's natural notch size.
    func values(base: CGSize) -> (width: Double, height: Double, bottom: Double, top: Double) {
        let w = Double(base.width), h = Double(base.height)
        switch self {
        case .notch: return (w, h, h * 0.30, h * 0.16)
        case .wide: return (w * 1.65, h, h * 0.36, h * 0.16)
        case .medium: return (w * 2.0, h * 2.7, 24, h * 0.18)
        case .large: return (w * 2.6, h * 5.6, 38, h * 0.20)
        }
    }
}

/// How the island opens.
enum OpenMode: String, CaseIterable, Identifiable {
    case hover, click, never

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hover: return "On Hover"
        case .click: return "On Click"
        case .never: return "Never (Decoration Only)"
        }
    }
}

final class IslandSettings: ObservableObject {
    private let defaults: UserDefaults

    @Published var isVisible: Bool { didSet { defaults.set(isVisible, forKey: Keys.visible) } }
    @Published var width: Double { didSet { defaults.set(width, forKey: Keys.width) } }
    @Published var height: Double { didSet { defaults.set(height, forKey: Keys.height) } }
    @Published var bottomRadius: Double { didSet { defaults.set(bottomRadius, forKey: Keys.bottom) } }
    @Published var topRadius: Double { didSet { defaults.set(topRadius, forKey: Keys.top) } }
    @Published var springAnimation: Bool { didSet { defaults.set(springAnimation, forKey: Keys.spring) } }
    /// The display's name; empty means automatic (the MacBook's built-in display).
    @Published var screenName: String { didSet { defaults.set(screenName, forKey: Keys.screen) } }
    @Published var openMode: OpenMode { didSet { defaults.set(openMode.rawValue, forKey: Keys.openMode) } }
    @Published var showMusicWhilePlaying: Bool { didSet { defaults.set(showMusicWhilePlaying, forKey: Keys.music) } }
    /// Control-Option-N opens and closes the island from any app.
    @Published var shortcut: Bool { didSet { defaults.set(shortcut, forKey: Keys.shortcut) } }
    /// True when another app already uses Control-Option-N. Not saved.
    @Published var shortcutTaken = false
    /// Apps in the island: bundle identifiers, or paths for apps without one, in the order they were added.
    @Published var apps: [String] { didSet { defaults.set(apps, forKey: Keys.apps) } }
    /// Shows the row of apps in the open island.
    @Published var showApps: Bool { didSet { defaults.set(showApps, forKey: Keys.showApps) } }

    /// How many apps fit in the row of the open island.
    static let maxApps = 6

    /// Live activity: a moment on the island when the Mac is plugged in or its battery runs low.
    @Published var batteryActivity: Bool { didSet { defaults.set(batteryActivity, forKey: Keys.batteryActivity) } }
    /// Live activity: AirPods or other headphones connecting.
    @Published var headphonesActivity: Bool { didSet { defaults.set(headphonesActivity, forKey: Keys.headphonesActivity) } }
    /// Live activity: a timer you can start from the island or the menu bar.
    @Published var timerActivity: Bool { didSet { defaults.set(timerActivity, forKey: Keys.timerActivity) } }
    /// Live activity: a volume bar when the volume changes.
    @Published var volumeActivity: Bool { didSet { defaults.set(volumeActivity, forKey: Keys.volumeActivity) } }

    /// The welcome with the hello opens once for each new welcome: on the first launch, and again after a big update.
    static let welcome = 4
    /// The last welcome this Mac has seen; 0 before any.
    @Published var welcomeSeen: Int { didSet { defaults.set(welcomeSeen, forKey: Keys.welcomeSeen) } }

    let isFirstLaunch: Bool

    private enum Keys {
        static let visible = "isVisible", width = "width", height = "height"
        static let bottom = "bottomRadius", top = "topRadius", spring = "springAnimation", screen = "screenName"
        static let openMode = "openMode", music = "showMusicWhilePlaying", shortcut = "shortcut"
        static let apps = "apps", showApps = "showApps", welcomeSeen = "welcomeSeen"
        static let batteryActivity = "batteryActivity", headphonesActivity = "headphonesActivity", volumeActivity = "volumeActivity"
        static let timerActivity = "timerActivity"
    }

    init(defaults d: UserDefaults = .standard) {
        defaults = d
        isFirstLaunch = d.object(forKey: Keys.width) == nil
        isVisible = d.object(forKey: Keys.visible) as? Bool ?? true
        springAnimation = d.object(forKey: Keys.spring) as? Bool ?? true
        screenName = d.string(forKey: Keys.screen) ?? ""
        width = d.object(forKey: Keys.width) as? Double ?? 200
        height = d.object(forKey: Keys.height) as? Double ?? 33
        bottomRadius = d.object(forKey: Keys.bottom) as? Double ?? 10
        topRadius = d.object(forKey: Keys.top) as? Double ?? 5
        openMode = d.string(forKey: Keys.openMode).flatMap(OpenMode.init(rawValue:)) ?? .hover
        showMusicWhilePlaying = d.object(forKey: Keys.music) as? Bool ?? true
        shortcut = d.object(forKey: Keys.shortcut) as? Bool ?? true
        apps = d.stringArray(forKey: Keys.apps) ?? []
        showApps = d.object(forKey: Keys.showApps) as? Bool ?? true
        welcomeSeen = d.integer(forKey: Keys.welcomeSeen)
        batteryActivity = d.object(forKey: Keys.batteryActivity) as? Bool ?? true
        headphonesActivity = d.object(forKey: Keys.headphonesActivity) as? Bool ?? true
        volumeActivity = d.object(forKey: Keys.volumeActivity) as? Bool ?? true
        timerActivity = d.object(forKey: Keys.timerActivity) as? Bool ?? true
        if isFirstLaunch { apply(.notch) }
    }

    var resolvedScreen: NSScreen? {
        let screens = NSScreen.screens
        if !screenName.isEmpty, let s = screens.first(where: { $0.localizedName == screenName }) { return s }
        return screens.first(where: { $0.isBuiltIn }) ?? NSScreen.main ?? screens.first
    }

    /// Puts every setting back to how it was on the first launch. Open at Login belongs to macOS and stays as it is.
    func resetToDefaults() {
        isVisible = true
        springAnimation = true
        screenName = ""
        openMode = .hover
        showMusicWhilePlaying = true
        shortcut = true
        showApps = true
        batteryActivity = true
        headphonesActivity = true
        volumeActivity = true
        timerActivity = true
        apply(.notch)
    }

    /// Adds the apps among `urls` that aren't in the island yet, as long as there's room.
    /// Returns how many were added.
    @discardableResult
    func addApps(_ urls: [URL]) -> Int {
        var list = apps
        for url in urls {
            guard list.count < Self.maxApps, let id = IslandApp.id(for: url), !list.contains(id) else { continue }
            list.append(id)
        }
        let added = list.count - apps.count
        if added > 0 { apps = list }
        return added
    }

    func removeApp(_ id: String) {
        apps.removeAll { $0 == id }
    }

    /// The preset the island looks like right now, if any.
    var matchingPreset: IslandPreset? {
        let base = resolvedScreen?.naturalNotchSize ?? CGSize(width: 200, height: 33)
        return IslandPreset.allCases.first { preset in
            let v = preset.values(base: base)
            return v.width.rounded() == width && v.height.rounded() == height && v.bottom.rounded() == bottomRadius && v.top.rounded() == topRadius
        }
    }

    func apply(_ preset: IslandPreset) {
        let base = resolvedScreen?.naturalNotchSize ?? CGSize(width: 200, height: 33)
        let v = preset.values(base: base)
        width = v.width.rounded()
        height = v.height.rounded()
        bottomRadius = v.bottom.rounded()
        topRadius = v.top.rounded()
    }
}
