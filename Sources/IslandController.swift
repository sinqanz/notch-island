import AppKit
import SwiftUI
import Combine

/// A borderless panel above the menu bar. It only catches the mouse while the pointer is on the
/// island; everywhere else clicks go straight through to whatever is underneath.
final class IslandWindow: NSPanel {
    static let islandLevel = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 10, height: 10),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = Self.islandLevel
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        ignoresMouseEvents = true
        acceptsMouseMovedEvents = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        isMovable = false
        becomesKeyOnlyIfNeeded = true
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    // Allows the window to sit in the menu bar area at the very top.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Buttons react to the first click, without the app having to come to the front.
final class IslandHostingView<Content: View>: NSHostingView<Content> {
    required init(rootView: Content) { super.init(rootView: rootView) }
    required init?(coder: NSCoder) { fatalError() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class IslandController {
    private let settings: IslandSettings
    private let model: IslandModel
    private let window = IslandWindow()
    private var monitors: [Any] = []
    private var openWork: DispatchWorkItem?
    private var closeWork: DispatchWorkItem?
    private var pollTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    /// Keeps the island open, for screenshots (`-NIExpanded YES`).
    private let pinnedOpen = UserDefaults.standard.bool(forKey: "NIExpanded")
    /// Opened with the keyboard shortcut: stays open until the shortcut is pressed again, a click lands
    /// somewhere else, or the pointer passes over the island and leaves it again.
    private var heldByShortcut = false
    /// Opens and closes the island on its own every few seconds, for screen recordings (`-NIDemoLoop YES`).
    private let demoLoop = UserDefaults.standard.bool(forKey: "NIDemoLoop")

    /// `content` is the SwiftUI island in an `IslandHostingView`; the app delegate creates it on the main actor.
    init(settings: IslandSettings, model: IslandModel, content: NSView) {
        self.settings = settings
        self.model = model
        window.contentView = content
        model.onDragOver = { [weak self] in self?.openForDrop() }

        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.settingsChanged() }
            .store(in: &cancellables)

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.layout()
        }

        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { [weak self] _ in
            self?.mouseMoved()
        }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { [weak self] event in
            self?.mouseMoved()
            return event
        }) { monitors.append(m) }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            self?.clickedElsewhere()
        }) { monitors.append(m) }

        layout()
        updateVisibility()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self else { return }
            self.model.appeared = true
            if self.pinnedOpen { self.expand() }
        }
        if demoLoop {
            Timer.scheduledTimer(withTimeInterval: 2.4, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.model.isExpanded ? self.collapse() : self.expand()
            }
        }
    }

    // MARK: Window

    private func settingsChanged() {
        layout()
        updateVisibility()
        // Hiding the island, or switching to "Never", closes it right away instead of leaving it
        // open in the background until the pointer moves again.
        if (settings.openMode == .never || !settings.isVisible), !pinnedOpen, model.isExpanded { collapse() }
        mouseMoved()
    }

    /// The window is a fixed canvas big enough for the open island, so SwiftUI can animate freely.
    private func layout() {
        guard let screen = settings.resolvedScreen else { return }
        let sf = screen.frame
        // Leave room for the row of apps, so the island can grow into it while apps are dragged over it.
        let open = model.size(for: .expanded, appRow: settings.showApps, timerRow: settings.timerActivity), compact = model.size(for: .compact)
        let activity = model.size(for: .activity)
        let w = min(max(open.width, compact.width + 2 * model.bubbleRoom, activity.width) + 80, sf.width).rounded()
        let h = min(max(open.height, CGFloat(settings.height)) + 50, sf.height).rounded()
        let frame = NSRect(x: (sf.midX - w / 2).rounded(), y: sf.maxY - h, width: w, height: h)
        if window.frame != frame { window.setFrame(frame, display: true) }
    }

    private func updateVisibility() {
        if settings.isVisible {
            if !window.isVisible { window.orderFrontRegardless() }
        } else if window.isVisible {
            window.orderOut(nil)
        }
    }

    /// Where the island is on screen in `state`.
    private func islandRect(_ state: IslandState) -> NSRect {
        let size = model.size(for: state)
        let f = window.frame
        return NSRect(x: f.midX - size.width / 2, y: f.maxY - size.height, width: size.width, height: size.height)
    }

    // MARK: Mouse

    private func mouseMoved() {
        guard !demoLoop else { return }
        guard settings.isVisible, settings.openMode != .never || pinnedOpen else {
            window.ignoresMouseEvents = true
            return
        }
        // The music bubble beside a running timer counts as part of the island.
        let bubble = model.showsMusicBubble(in: model.state) ? model.bubbleRoom : 0
        var zone = islandRect(model.state).insetBy(dx: -4 - bubble, dy: 0)
        zone.size.height += 4   // the very top row of pixels counts too
        let inside = zone.contains(NSEvent.mouseLocation)
        if window.ignoresMouseEvents == inside { window.ignoresMouseEvents = !inside }

        // While a mouse button is held, someone is dragging a window, a file or the progress bar.
        // Don't pop open under them, and don't close while they're scrubbing.
        if NSEvent.pressedMouseButtons != 0 {
            openWork?.cancel()
            openWork = nil
            if model.isExpanded { cancelClose() }
            return
        }

        if heldByShortcut {
            guard inside else { return }
            heldByShortcut = false   // from here on it behaves as if the pointer opened it
        }

        switch settings.openMode {
        case .hover:
            inside ? scheduleOpen() : scheduleClose()
        case .click:
            if inside { cancelClose() }
        case .never:
            break
        }
    }

    /// Apps are dragged over the island: open it so they can be dropped into its row of apps.
    /// It closes again as usual once the drag is over and the pointer leaves.
    private func openForDrop() {
        guard settings.isVisible, !demoLoop else { return }
        cancelClose()
        openWork?.cancel()
        openWork = nil
        if !model.isExpanded { expand() }
    }

    /// The keyboard shortcut: opens the island, or closes it if it's open.
    func toggleFromShortcut() {
        guard settings.isVisible, settings.openMode != .never, !demoLoop else { return }
        if model.isExpanded {
            collapse()
        } else {
            openWork?.cancel()
            openWork = nil
            heldByShortcut = true
            expand()
        }
    }

    private func clickedElsewhere() {
        // Clicks on the island itself go to the island's window, so this is always a click outside.
        guard model.isExpanded, !pinnedOpen else { return }
        collapse()
    }

    private func scheduleOpen() {
        cancelClose()
        guard !model.isExpanded, openWork == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            self?.openWork = nil
            self?.expand()
        }
        openWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    private func scheduleClose() {
        openWork?.cancel()
        openWork = nil
        guard model.isExpanded, closeWork == nil, !pinnedOpen else { return }
        let work = DispatchWorkItem { [weak self] in
            self?.closeWork = nil
            self?.collapse()
        }
        closeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private func cancelClose() {
        closeWork?.cancel()
        closeWork = nil
    }

    private func expand() {
        model.setExpanded(true)
        // A gentle check while open, in case a mouse event goes missing.
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.mouseMoved() }
    }

    private func collapse() {
        heldByShortcut = false
        cancelClose()
        pollTimer?.invalidate()
        pollTimer = nil
        model.setExpanded(false)
        mouseMoved()
    }
}
