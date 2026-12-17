import AppKit
import UniformTypeIdentifiers

/// An app kept in the island (Beta): dragged onto it or added in the settings.
struct IslandApp: Identifiable, Equatable {
    /// What gets saved: the bundle identifier, or the path for the rare app without one.
    let id: String
    let url: URL
    let name: String
    let icon: NSImage

    /// Looks the app up from its saved id, so it still opens after it was moved or updated.
    /// Nil when the app is no longer on this Mac.
    init?(id: String) {
        let found: URL?
        if id.hasPrefix("/") {
            found = FileManager.default.fileExists(atPath: id) ? URL(fileURLWithPath: id) : nil
        } else {
            found = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
        }
        guard let url = found else { return nil }
        self.id = id
        self.url = url
        name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        icon = NSWorkspace.shared.icon(forFile: url.path)
    }

    /// The id to save for the app at `url`, or nil when `url` isn't an app.
    static func id(for url: URL) -> String? {
        guard url.pathExtension.lowercased() == "app", FileManager.default.fileExists(atPath: url.path) else { return nil }
        return Bundle(url: url)?.bundleIdentifier ?? url.path
    }

    static func == (a: IslandApp, b: IslandApp) -> Bool { a.id == b.id }

    func open() {
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    func showInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

enum AppPicker {
    /// Lets you pick apps from the Applications folder and hands back their locations.
    static func choose(_ done: @escaping ([URL]) -> Void) {
        let panel = NSOpenPanel()
        panel.title = "Add Apps to the Island"
        panel.prompt = "Add"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        // Notch Island has no Dock icon, so bring it forward for the panel to show up on top.
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { response in
            done(response == .OK ? panel.urls : [])
        }
    }
}
