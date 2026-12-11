import AppKit
import Combine

enum IslandPreset: String, CaseIterable, Identifiable {
    case notch, wide, medium, large

    var id: String { rawValue }

    var title: String {
        switch self {
        case .notch: return "Echte Notch"
        case .wide: return "Breit"
        case .medium: return "Mittel"
        case .large: return "Groß"
        }
    }

    /// Werte relativ zur natürlichen Notch-Größe des Bildschirms.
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

final class IslandSettings: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var isVisible: Bool { didSet { defaults.set(isVisible, forKey: Keys.visible) } }
    @Published var width: Double { didSet { defaults.set(width, forKey: Keys.width) } }
    @Published var height: Double { didSet { defaults.set(height, forKey: Keys.height) } }
    @Published var bottomRadius: Double { didSet { defaults.set(bottomRadius, forKey: Keys.bottom) } }
    @Published var topRadius: Double { didSet { defaults.set(topRadius, forKey: Keys.top) } }
    @Published var springAnimation: Bool { didSet { defaults.set(springAnimation, forKey: Keys.spring) } }
    /// Name des Bildschirms; leer = automatisch (eingebautes MacBook-Display).
    @Published var screenName: String { didSet { defaults.set(screenName, forKey: Keys.screen) } }

    let isFirstLaunch: Bool

    private enum Keys {
        static let visible = "isVisible", width = "width", height = "height"
        static let bottom = "bottomRadius", top = "topRadius", spring = "springAnimation", screen = "screenName"
    }

    init() {
        let d = UserDefaults.standard
        isFirstLaunch = d.object(forKey: Keys.width) == nil
        isVisible = d.object(forKey: Keys.visible) as? Bool ?? true
        springAnimation = d.object(forKey: Keys.spring) as? Bool ?? true
        screenName = d.string(forKey: Keys.screen) ?? ""
        width = d.object(forKey: Keys.width) as? Double ?? 200
        height = d.object(forKey: Keys.height) as? Double ?? 33
        bottomRadius = d.object(forKey: Keys.bottom) as? Double ?? 10
        topRadius = d.object(forKey: Keys.top) as? Double ?? 5
        if isFirstLaunch { apply(.notch) }
    }

    var resolvedScreen: NSScreen? {
        let screens = NSScreen.screens
        if !screenName.isEmpty, let s = screens.first(where: { $0.localizedName == screenName }) { return s }
        return screens.first(where: { $0.isBuiltIn }) ?? NSScreen.main ?? screens.first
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
