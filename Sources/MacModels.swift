import AppKit

/// Mac-Modelle, auf die Notch Island abgestimmt ist. Neue Modelle kommen mit den Updates dazu.
struct MacModel {
    let identifiers: [String]
    let name: String
    let since: String
}

enum MacModels {
    static let supported: [MacModel] = [
        MacModel(identifiers: ["MacBookPro14,1", "MacBookPro14,2"], name: "MacBook Pro 13 Zoll (2017)", since: "1.0"),
        MacModel(identifiers: ["MacBookPro14,3"], name: "MacBook Pro 15 Zoll (2017)", since: "1.0"),
    ]

    /// z. B. „MacBookPro14,1“
    static let identifier: String = {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        guard size > 0 else { return "Mac" }
        var buffer = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.model", &buffer, &size, nil, 0)
        return String(cString: buffer)
    }()

    static var current: MacModel? {
        supported.first { $0.identifiers.contains(identifier) }
    }

    static var hasRealNotch: Bool {
        NSScreen.screens.contains { $0.isBuiltIn && $0.safeAreaInsets.top > 0 }
    }
}

/// Maße der echten Notch des 14-Zoll-MacBook-Pro (185 × 32 pt bei 1512 pt auf 302 mm Displaybreite).
enum RealNotch {
    static let widthMM: CGFloat = 37.0
    static let heightMM: CGFloat = 6.4
}
