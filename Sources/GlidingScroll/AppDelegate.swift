import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings()
    private lazy var engine = ScrollEngine(settings: settings)
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var permissionTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let image = NSImage(systemSymbolName: "computermouse", accessibilityDescription: "Gliding Scroll")
        image?.isTemplate = true
        statusItem.button?.image = image
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        engine.onPermissionLost = { [weak self] in self?.update() }
        if !AXIsProcessTrusted() { requestPermission() }
        update()
    }

    /// Brings the engine in line with the settings and the current permission.
    private func update() {
        permissionTimer?.invalidate()
        permissionTimer = nil
        if !settings.enabled {
            engine.stop()
        } else if !(AXIsProcessTrusted() && engine.start()) {
            // macOS sends no notification when the permission is granted.
            let timer = Timer(timeInterval: 2, repeats: false) { [weak self] _ in self?.update() }
            RunLoop.main.add(timer, forMode: .common)
            permissionTimer = timer
        }
        statusItem.button?.appearsDisabled = !engine.isRunning
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !AXIsProcessTrusted() {
            menu.addItem(item("Grant Accessibility Access…", #selector(openPermissionSettings)))
            menu.addItem(.separator())
        }
        menu.addItem(item("Smooth Scrolling", #selector(toggleEnabled), on: settings.enabled))
        if let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier {
            let entry = item("Disable in \(app.localizedName ?? id)", #selector(toggleExcluded(_:)),
                             on: settings.excludedApps.contains(id))
            entry.representedObject = id
            menu.addItem(entry)
        }
        menu.addItem(.separator())
        menu.addItem(submenu("Step Size", Settings.stepPresets, settings.step, #selector(setStep(_:))))
        menu.addItem(submenu("Smoothness", Settings.smoothnessPresets, settings.stiffness, #selector(setSmoothness(_:))))
        menu.addItem(submenu("Acceleration", Settings.accelerationPresets, settings.acceleration, #selector(setAcceleration(_:))))
        menu.addItem(item("Zoom with Control + Wheel", #selector(toggleControlZoom), on: settings.controlZoom))
        menu.addItem(.separator())
        menu.addItem(item("Launch at Login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled))
        menu.addItem(NSMenuItem(title: "Quit Gliding Scroll", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func item(_ title: String, _ action: Selector, on: Bool = false) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = on ? .on : .off
        return item
    }

    private func submenu(_ title: String, _ presets: [Preset], _ current: Double, _ action: Selector) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu()
        for preset in presets {
            let entry = item(preset.title, action, on: preset.value == current)
            entry.representedObject = preset.value
            menu.addItem(entry)
        }
        parent.submenu = menu
        return parent
    }

    // MARK: - Actions

    private func requestPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    @objc private func openPermissionSettings() {
        requestPermission()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    @objc private func toggleEnabled() {
        settings.enabled.toggle()
        update()
    }

    @objc private func toggleExcluded(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        settings.excludedApps.formSymmetricDifference([id])
    }

    @objc private func toggleControlZoom() { settings.controlZoom.toggle() }

    @objc private func setStep(_ sender: NSMenuItem) { settings.step = sender.representedObject as! Double }
    @objc private func setSmoothness(_ sender: NSMenuItem) { settings.stiffness = sender.representedObject as! Double }
    @objc private func setAcceleration(_ sender: NSMenuItem) { settings.acceleration = sender.representedObject as! Double }

    @objc private func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }
}
