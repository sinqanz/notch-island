import AppKit
import Carbon.HIToolbox
import SwiftUI
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = IslandSettings()
    private lazy var player = NowPlaying()
    private lazy var activities = LiveActivities(settings: settings)
    private lazy var model = IslandModel(settings: settings, player: player, activities: activities)
    private var island: IslandController?
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var welcomeWindow: NSWindow?
    private var visibleItem: NSMenuItem?
    private var openItem: NSMenuItem?
    private var timerItem: NSMenuItem?
    private var stopTimerItem: NSMenuItem?
    private var hotKey: HotKey?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        // `-NIAppearance dark` or `light` overrides the Mac's appearance, for screenshots of both.
        switch UserDefaults.standard.string(forKey: "NIAppearance") {
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        default: break
        }
        if UserDefaults.standard.bool(forKey: "NIDemo") { Demo.fill(player) }
        let content = IslandHostingView(rootView: IslandRootView(model: model))
        content.sizingOptions = []
        island = IslandController(settings: settings, model: model, content: content)
        installStatusItem()
        activities.start()
        showDemoActivity()
        settings.$shortcut.sink { [weak self] on in self?.setShortcut(on) }.store(in: &cancellables)
        // The welcome opens on the first launch, and once after updating to a version with a new one.
        if settings.welcomeSeen < IslandSettings.welcome { openWelcome() }
        // `-NIOpenSettings YES` opens the settings right away, for screenshots.
        if UserDefaults.standard.bool(forKey: "NIOpenSettings") { openSettings() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return true
    }

    // MARK: Menu bar

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = Self.statusImage()
        item.button?.toolTip = "Notch Island"

        let menu = NSMenu()
        menu.delegate = self
        let visible = NSMenuItem(title: "Show Island", action: #selector(toggleVisible), keyEquivalent: "")
        visible.target = self
        menu.addItem(visible)
        visibleItem = visible
        let open = NSMenuItem(title: "Open Island", action: #selector(toggleOpen), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        openItem = open

        let timerItem = NSMenuItem(title: "Start Timer", action: nil, keyEquivalent: "")
        let timers = NSMenu()
        for minutes in IslandTimer.presets {
            let mi = NSMenuItem(title: minutes == 60 ? "1 Hour" : "\(minutes) Minute\(minutes == 1 ? "" : "s")", action: #selector(startTimer(_:)), keyEquivalent: "")
            mi.target = self
            mi.tag = minutes
            timers.addItem(mi)
        }
        timerItem.submenu = timers
        menu.addItem(timerItem)
        self.timerItem = timerItem
        let stopTimer = NSMenuItem(title: "Stop Timer", action: #selector(stopTimer), keyEquivalent: "")
        stopTimer.target = self
        menu.addItem(stopTimer)
        stopTimerItem = stopTimer

        let presetsItem = NSMenuItem(title: "Preset", action: nil, keyEquivalent: "")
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
        let welcome = NSMenuItem(title: "Welcome to Notch Island…", action: #selector(openWelcome), keyEquivalent: "")
        welcome.target = self
        menu.addItem(welcome)
        let prefs = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        prefs.target = self
        menu.addItem(prefs)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Notch Island", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        item.menu = menu
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        visibleItem?.state = settings.isVisible ? .on : .off
        openItem?.isHidden = !settings.isVisible || settings.openMode == .never
        // Show the shortcut next to the item while it's on.
        openItem?.keyEquivalent = settings.shortcut && !settings.shortcutTaken ? "n" : ""
        openItem?.keyEquivalentModifierMask = [.control, .option]
        timerItem?.isHidden = !settings.timerActivity || activities.timer.isActive
        stopTimerItem?.isHidden = !settings.timerActivity || !activities.timer.isActive
    }

    @objc private func toggleVisible() { settings.isVisible.toggle() }
    @objc private func startTimer(_ sender: NSMenuItem) { activities.timer.start(seconds: Double(sender.tag) * 60) }
    @objc private func stopTimer() { activities.timer.stop() }
    @objc private func toggleOpen() { island?.toggleFromShortcut() }

    private func setShortcut(_ on: Bool) {
        guard on != (hotKey != nil) else { return }
        hotKey = nil
        guard on else { settings.shortcutTaken = false; return }
        let key = HotKey(keyCode: kVK_ANSI_N, modifiers: controlKey | optionKey, id: 1) { [weak self] in
            self?.island?.toggleFromShortcut()
        }
        settings.shortcutTaken = !key.isRegistered
        hotKey = key.isRegistered ? key : nil
    }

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
            // Above the island, so the window stays visible even when the island is huge.
            w.level = NSWindow.Level(rawValue: IslandWindow.islandLevel.rawValue + 1)
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// `-NIActivity charging`, `low`, `headphones` or `volume` shows that live activity, and `timer` starts a five-minute timer; every seven seconds, for screenshots and recordings.
    private func showDemoActivity() {
        let kind: LiveActivities.Kind
        switch UserDefaults.standard.string(forKey: "NIActivity") {
        case "charging": kind = .power(percent: 80, charging: true)
        case "low": kind = .lowBattery(percent: 20)
        case "headphones": kind = .headphones(name: "AirPods Pro", symbol: "airpodspro")
        case "volume": kind = .volume(level: 0.62, muted: false)
        case "timer":
            activities.timer.start(seconds: 299)
            return
        default: return
        }
        Timer.scheduledTimer(withTimeInterval: 7, repeats: true) { [weak self] _ in self?.activities.show(kind, for: 3.5) }.fire()
    }

    /// The setup with the hello. `-NIWelcomePage <n>` opens it on page n, for screenshots.
    @objc func openWelcome() {
        if welcomeWindow == nil {
            let page = WelcomePage(rawValue: UserDefaults.standard.integer(forKey: "NIWelcomePage")) ?? .hello
            let view = WelcomeView(settings: settings, page: page, finish: { [weak self] in self?.welcomeWindow?.close() })
            let w = NSWindow(contentViewController: NSHostingController(rootView: view))
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.title = "Welcome to Notch Island"
            w.isMovableByWindowBackground = true
            // Like the setup assistant: light or dark with the Mac, and only a close button.
            w.backgroundColor = .windowBackgroundColor
            w.standardWindowButton(.miniaturizeButton)?.isHidden = true
            w.standardWindowButton(.zoomButton)?.isHidden = true
            w.isReleasedWhenClosed = false
            w.level = NSWindow.Level(rawValue: IslandWindow.islandLevel.rawValue + 1)
            w.center()
            // Seen is seen, even when it's closed early. It can always be opened again from the menu.
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { [weak self] _ in
                guard let self else { return }
                self.settings.welcomeSeen = IslandSettings.welcome
                self.welcomeWindow = nil
            }
            welcomeWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        welcomeWindow?.makeKeyAndOrderFront(nil)
    }

    /// Small icon: a screen outline with a notch at the top.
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

    // A minimal main menu so ⌘C, ⌘V, ⌘W and ⌘Q work in the settings window.
    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "Quit Notch Island", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        edit.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        edit.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        edit.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        edit.addItem(NSMenuItem(title: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }
}

if let i = CommandLine.arguments.firstIndex(of: "--render-island"), i + 1 < CommandLine.arguments.count {
    let folder = URL(fileURLWithPath: CommandLine.arguments[i + 1])
    Task { @MainActor in
        Demo.render(to: folder)
        exit(0)
    }
    RunLoop.main.run()
}

// Prints what's playing right now, to check the music connection (`NotchIsland --now-playing`).
if CommandLine.arguments.contains("--now-playing") {
    let backend = NowPlaying.makeBackend()
    backend?.onUpdate = { s in
        print(s.title.isEmpty ? "Nothing is playing." : "\(s.isPlaying ? "Playing" : "Paused"): \(s.title) – \(s.artist) [\(Int(s.elapsed + (s.isPlaying ? Date().timeIntervalSince(s.timestamp) : 0)))/\(Int(s.duration)) s, app: \(s.bundleIdentifier ?? "?"), artwork: \(s.artworkData != nil)]")
        exit(0)
    }
    print("Backend: \(backend.map { String(describing: type(of: $0)) } ?? "none")")
    backend?.start()
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { print("No answer."); exit(1) }
    RunLoop.main.run()
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
