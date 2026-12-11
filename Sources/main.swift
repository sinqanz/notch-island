import AppKit
import SwiftUI
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = IslandSettings()
    private var island: IslandController?
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var visibleItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        island = IslandController(settings: settings)
        installStatusItem()
        if settings.isFirstLaunch { openSettings() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return true
    }

    // MARK: Menüleiste

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = Self.statusImage()
        item.button?.toolTip = "Notch Island"

        let menu = NSMenu()
        menu.delegate = self
        let visible = NSMenuItem(title: "Insel anzeigen", action: #selector(toggleVisible), keyEquivalent: "")
        visible.target = self
        menu.addItem(visible)
        visibleItem = visible

        let presetsItem = NSMenuItem(title: "Vorlage", action: nil, keyEquivalent: "")
        let presets = NSMenu()
        for (i, p) in IslandPreset.allCases.enumerated() {
            let mi = NSMenuItem(title: p.title, action: #selector(applyPreset(_:)), keyEquivalent: "")
            mi.target = self
            mi.tag = i
            presets.addItem(mi)
        }
        presetsItem.submenu = presets
        menu.addItem(presetsItem)

        menu.addItem(.separator())
        let prefs = NSMenuItem(title: "Einstellungen …", action: #selector(openSettings), keyEquivalent: ",")
        prefs.target = self
        menu.addItem(prefs)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Notch Island beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        item.menu = menu
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        visibleItem?.state = settings.isVisible ? .on : .off
    }

    @objc private func toggleVisible() { settings.isVisible.toggle() }

    @objc private func applyPreset(_ sender: NSMenuItem) {
        settings.apply(IslandPreset.allCases[sender.tag])
        settings.isVisible = true
    }

    @objc func openSettings() {
        if settingsWindow == nil {
            let host = NSHostingController(rootView: SettingsView(settings: settings))
            let w = NSWindow(contentViewController: host)
            w.title = "Notch Island"
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            // Über der Insel, damit das Fenster auch bei einer riesigen Insel sichtbar bleibt.
            w.level = NSWindow.Level(rawValue: IslandWindow.islandLevel.rawValue + 1)
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// Kleines Symbol: Bildschirmrahmen mit Notch oben.
    private static func statusImage() -> NSImage {
        let size = NSSize(width: 20, height: 14)
        let img = NSImage(size: size, flipped: false) { rect in
            let frame = NSBezierPath(roundedRect: rect.insetBy(dx: 1.5, dy: 1.5), xRadius: 2.5, yRadius: 2.5)
            frame.lineWidth = 1.3
            NSColor.black.setStroke()
            frame.stroke()
            let m = IslandShape.metrics(bodyWidth: 7, height: 4.2, bottomRadius: 1.2, topRadius: 0.8)
            let path = IslandShape.path(m, origin: CGPoint(x: rect.midX - m.totalWidth / 2, y: rect.maxY - 1.5 - m.height))
            NSColor.black.setFill()
            let ctx = NSGraphicsContext.current!.cgContext
            ctx.addPath(path)
            ctx.fillPath()
            return true
        }
        img.isTemplate = true
        return img
    }

    // Minimales Hauptmenü, damit ⌘C/⌘V/⌘W/⌘Q im Einstellungsfenster funktionieren.
    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "Notch Island beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Bearbeiten")
        edit.addItem(NSMenuItem(title: "Ausschneiden", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        edit.addItem(NSMenuItem(title: "Kopieren", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        edit.addItem(NSMenuItem(title: "Einsetzen", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        edit.addItem(NSMenuItem(title: "Alles auswählen", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        edit.addItem(NSMenuItem(title: "Fenster schließen", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
