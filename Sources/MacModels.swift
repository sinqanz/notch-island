import AppKit

/// The Mac models Notch Island has been fine-tuned for. New models arrive with updates.
struct MacModel {
    let identifiers: [String]
    let name: String
    let since: String
}

enum MacModels {
    static let supported: [MacModel] = [
        MacModel(identifiers: ["MacBookPro14,1", "MacBookPro14,2"], name: "MacBook Pro 13-inch (2017)", since: "1.0"),
        MacModel(identifiers: ["MacBookPro14,3"], name: "MacBook Pro 15-inch (2017)", since: "1.0"),
    ]

    /// For example "MacBookPro14,1".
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

/// The real notch of the 14-inch MacBook Pro (185 × 32 pt at 1512 pt across a 302 mm wide display).
enum RealNotch {
    static let widthMM: CGFloat = 37.0
    static let heightMM: CGFloat = 6.4
}
