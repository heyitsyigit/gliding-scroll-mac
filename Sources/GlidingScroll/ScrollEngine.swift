import AppKit
import GlideCore

/// Intercepts notched wheel events and replaces them with pixel scrolling,
/// one step per display frame. Everything runs on the main run loop.
final class ScrollEngine: NSObject {
    /// Tags our own events so the tap lets them through.
    private static let marker: Int64 = 0x474C_4944

    private let settings: Settings
    private let menuZoom = MenuZoom()
    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?

    private var vertical = GlideAxis()
    private var horizontal = GlideAxis()
    private var verticalAccelerator = NotchAccelerator()
    private var horizontalAccelerator = NotchAccelerator()

    private var displayLink: CADisplayLink?
    private var linkedScreen: NSScreen?
    private var lastFrame: CFTimeInterval?

    /// Called when macOS disables the tap because permission was withdrawn.
    var onPermissionLost: (() -> Void)?

    init(settings: Settings) {
        self.settings = settings
        super.init()
        NotificationCenter.default.addObserver(
            self, selector: #selector(dropDisplayLink),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    var isRunning: Bool { tap != nil }

    /// Returns false if the event tap could not be created.
    func start() -> Bool {
        guard tap == nil else { return true }
        let callback: CGEventTapCallBack = { _, type, event, info in
            let engine = Unmanaged<ScrollEngine>.fromOpaque(info!).takeUnretainedValue()
            return engine.handle(type, event) ? nil : Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: CGEventMask(1) << CGEventType.scrollWheel.rawValue,
            callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return false }
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.tap = tap
        tapSource = source
        return true
    }

    func stop() {
        if let tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), tapSource, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        tapSource = nil
        dropDisplayLink()
    }

    // MARK: - Input

    /// Returns true if the event was consumed.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if AXIsProcessTrusted(), let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            } else {
                // Let the callback return before tearing the tap down.
                DispatchQueue.main.async { [weak self] in
                    self?.stop()
                    self?.onPermissionLost?()
                }
            }
            return false
        }
        // Trackpads, Magic Mouse and other smoothing tools send continuous events.
        guard type == .scrollWheel,
              event.getIntegerValueField(.eventSourceUserData) != Self.marker,
              event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0
        else { return false }

        let app = NSWorkspace.shared.frontmostApplication
        if let id = app?.bundleIdentifier, settings.excludedApps.contains(id) {
            stopGlide()
            return false
        }
        // Modified scrolling usually means zoom, where notches are expected.
        let modifiers = event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
        guard modifiers.subtracting(.maskShift).isEmpty else {
            stopGlide()
            return modifiers == .maskControl && settings.controlZoom && zoom(event, in: app)
        }

        var y = Self.direction(event, .scrollWheelEventDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis1)
        var x = Self.direction(event, .scrollWheelEventDeltaAxis2, .scrollWheelEventFixedPtDeltaAxis2)
        guard x != 0 || y != 0 else { return false }
        if event.flags.contains(.maskShift), x == 0 { swap(&x, &y) }

        guard startDisplayLink() else { return false }
        let now = CACurrentMediaTime()
        if y != 0 {
            vertical.add(Double(y) * settings.step * verticalAccelerator.multiplier(
                at: now, direction: y, strength: settings.acceleration))
        }
        if x != 0 {
            horizontal.add(Double(x) * settings.step * horizontalAccelerator.multiplier(
                at: now, direction: x, strength: settings.acceleration))
        }
        return true
    }

    /// Control + wheel: one zoom step per notch, as on Windows.
    private func zoom(_ event: CGEvent, in app: NSRunningApplication?) -> Bool {
        let y = Self.direction(event, .scrollWheelEventDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis1)
        guard y != 0, let app, let original = event.copy() else { return false }
        // Posted again if the app has no zoom commands; the marker lets it pass the tap.
        original.setIntegerValueField(.eventSourceUserData, value: Self.marker)
        return menuZoom.step(y, in: app, orElsePost: original)
    }

    /// Only the sign is used: macOS's own acceleration is what makes the
    /// magnitude erratic, so NotchAccelerator replaces it.
    private static func direction(_ event: CGEvent, _ line: CGEventField, _ fixed: CGEventField) -> Int {
        let lines = event.getIntegerValueField(line)
        if lines != 0 { return Int(lines.signum()) }
        let precise = event.getDoubleValueField(fixed)
        return precise == 0 ? 0 : (precise > 0 ? 1 : -1)
    }

    // MARK: - Output

    /// Runs the animation in step with the display under the pointer.
    private func startDisplayLink() -> Bool {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(pointer, $0.frame, false) })
                ?? NSScreen.main else { return false }
        if displayLink == nil || linkedScreen != screen {
            displayLink?.invalidate()
            let link = screen.displayLink(target: self, selector: #selector(frame(_:)))
            let fps = Float(max(screen.maximumFramesPerSecond, 1))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: min(60, fps), maximum: fps, preferred: fps)
            link.add(to: .main, forMode: .common)
            displayLink = link
            linkedScreen = screen
            lastFrame = nil
        } else if displayLink?.isPaused == true {
            lastFrame = nil
            displayLink?.isPaused = false
        }
        return true
    }

    @objc private func frame(_ link: CADisplayLink) {
        let elapsed = lastFrame.map { link.targetTimestamp - $0 } ?? link.duration
        lastFrame = link.targetTimestamp
        let dt = min(max(elapsed, 0), 0.05)

        let y = vertical.advance(by: dt, stiffness: settings.stiffness)
        let x = horizontal.advance(by: dt, stiffness: settings.stiffness)
        if x != 0 || y != 0 { post(x: x, y: y) }
        if !vertical.isActive && !horizontal.isActive { link.isPaused = true }
    }

    private func post(x: Int, y: Int) {
        guard let event = CGEvent(
            scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
            wheel1: Int32(clamping: y), wheel2: Int32(clamping: x), wheel3: 0) else { return }
        event.setIntegerValueField(.eventSourceUserData, value: Self.marker)
        // Shift is already applied, and a modifier pressed mid-glide must not zoom.
        event.flags = []
        event.post(tap: .cgSessionEventTap)
    }

    private func stopGlide() {
        vertical.stop()
        horizontal.stop()
    }

    @objc private func dropDisplayLink() {
        stopGlide()
        displayLink?.invalidate()
        displayLink = nil
        linkedScreen = nil
        lastFrame = nil
    }
}
