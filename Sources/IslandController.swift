import AppKit
import Combine
import QuartzCore

/// A borderless, click-through window that sits above the menu bar.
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
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        isMovable = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    // Allows the window to sit in the menu bar area at the very top.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

final class IslandView: NSView {
    let shape = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(shape)
        shape.fillColor = NSColor.black.cgColor
        shape.allowsEdgeAntialiasing = true
        shape.actions = ["path": NSNull(), "bounds": NSNull(), "position": NSNull()]
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        shape.contentsScale = window?.backingScaleFactor ?? 2
    }
}

/// A simple damped spring that gives changes the bouncy Dynamic Island feel.
private struct Spring {
    var value: CGFloat
    var velocity: CGFloat = 0
    var target: CGFloat

    mutating func step(_ dt: CGFloat) {
        let stiffness: CGFloat = 230
        let damping: CGFloat = 2 * 0.72 * sqrt(stiffness)
        let force = -stiffness * (value - target) - damping * velocity
        velocity += force * dt
        value += velocity * dt
    }

    var isSettled: Bool { abs(value - target) < 0.05 && abs(velocity) < 0.5 }

    mutating func snap() { value = target; velocity = 0 }
}

final class IslandController {
    private let settings: IslandSettings
    private let window = IslandWindow()
    private let view = IslandView()
    private var springs: [Spring]      // width, height, bottom radius, shoulders
    private var timer: Timer?
    private var lastTick: CFTimeInterval = 0
    private var cancellables = Set<AnyCancellable>()

    init(settings: IslandSettings) {
        self.settings = settings
        let t = Self.targets(settings)
        if settings.springAnimation {
            // A small "pop in" when the app starts.
            springs = [Spring(value: t[0] * 0.45, target: t[0]),
                       Spring(value: t[1] * 0.6, target: t[1]),
                       Spring(value: t[2], target: t[2]),
                       Spring(value: t[3], target: t[3])]
        } else {
            springs = t.map { Spring(value: $0, target: $0) }
        }
        window.contentView = view

        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.settingsChanged() }
            .store(in: &cancellables)

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.render(fitWindow: true)
        }

        render(fitWindow: true)
        updateVisibility()
        if settings.springAnimation { startAnimating() }
    }

    private static func targets(_ s: IslandSettings) -> [CGFloat] {
        let maxW = s.resolvedScreen?.frame.width ?? 4000
        let maxH = s.resolvedScreen?.frame.height ?? 4000
        return [min(max(CGFloat(s.width), 4), maxW),
                min(max(CGFloat(s.height), 4), maxH),
                max(CGFloat(s.bottomRadius), 0),
                max(CGFloat(s.topRadius), 0)]
    }

    private func settingsChanged() {
        let t = Self.targets(settings)
        for i in springs.indices { springs[i].target = t[i] }
        updateVisibility()
        if settings.springAnimation {
            startAnimating()
        } else {
            stopAnimating()
            for i in springs.indices { springs[i].snap() }
            render(fitWindow: true)
        }
    }

    private func updateVisibility() {
        if settings.isVisible {
            if !window.isVisible { window.orderFrontRegardless() }
        } else if window.isVisible {
            window.orderOut(nil)
        }
    }

    // MARK: Animation

    private func startAnimating() {
        guard timer == nil else { return }
        lastTick = CACurrentMediaTime()
        let t = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stopAnimating() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        let now = CACurrentMediaTime()
        var elapsed = CGFloat(min(now - lastTick, 1.0 / 20.0))
        lastTick = now
        let step: CGFloat = 1.0 / 240.0
        while elapsed > 0 {
            let dt = min(step, elapsed)
            for i in springs.indices { springs[i].step(dt) }
            elapsed -= dt
        }
        if springs.allSatisfy({ $0.isSettled }) {
            for i in springs.indices { springs[i].snap() }
            stopAnimating()
            render(fitWindow: true)
        } else {
            render(fitWindow: false)
        }
    }

    // MARK: Drawing

    /// `fitWindow`: crop the window to the shape exactly. While animating, the window only grows
    /// (it never shrinks), so the shape and the window never jitter against each other.
    private func render(fitWindow: Bool) {
        guard let screen = settings.resolvedScreen else { return }
        let sf = screen.frame
        let m = IslandShape.metrics(bodyWidth: max(springs[0].value, 1),
                                    height: max(springs[1].value, 1),
                                    bottomRadius: springs[2].value,
                                    topRadius: springs[3].value)

        let needW = min(ceil(m.totalWidth) + 2, sf.width)
        let needH = min(ceil(m.height) + 1, sf.height)
        var winW = needW, winH = needH
        let current = window.frame
        let onSameScreen = current.maxY == sf.maxY && abs(current.midX - sf.midX) < 2
        if !fitWindow && onSameScreen {
            if current.width >= needW { winW = current.width } else { winW = min(needW + 80, sf.width) }
            if current.height >= needH { winH = current.height } else { winH = min(needH + 40, sf.height) }
        }

        let frame = NSRect(x: floor(sf.midX - winW / 2), y: sf.maxY - winH, width: winW, height: winH)
        if frame != current {
            window.setFrame(frame, display: false)
        }

        let origin = CGPoint(x: (sf.midX - m.totalWidth / 2) - frame.minX, y: winH - m.height)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        view.shape.frame = view.bounds
        view.shape.path = IslandShape.path(m, origin: origin)
        CATransaction.commit()
    }
}
