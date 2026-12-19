import AppKit
import Carbon

/// Zooms an app by pressing its own Zoom In and Zoom Out menu items through the
/// Accessibility API. Posting ⌘+ and ⌘- instead would depend on the keyboard
/// layout: the keys sit elsewhere, and AppKit moves ⌘+ to another key on some.
final class MenuZoom {
    struct Items { let zoomIn, zoomOut: AXUIElement }

    /// Accessibility calls wait for the other app, so they stay off the main
    /// thread, which carries all scrolling.
    private let queue = DispatchQueue(label: "MenuZoom")
    /// Where each app keeps its zoom commands: the indices that lead from the menu
    /// bar to the menu. Nil for an app that has none. Used on `queue` only.
    private var paths: [pid_t: [Int]?] = [:]
    /// The apps without zoom commands, for the main thread only.
    private var appsWithoutZoom: Set<pid_t> = []
    /// Steps handed to `queue` and not finished yet. Main thread only.
    private var pending = 0

    init() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1)
        // Menus are looked up again after every app switch, so a stale answer does not last.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            appsWithoutZoom.removeAll()
            queue.async { self.paths.removeAll() }
        }
    }

    /// Zooms one step in the given direction. Returns false if the wheel event
    /// should reach the app unchanged instead. `fallback` is posted if the app
    /// turns out to have no zoom commands.
    func step(_ direction: Int, in app: NSRunningApplication, orElsePost fallback: CGEvent) -> Bool {
        let pid = app.processIdentifier
        guard !appsWithoutZoom.contains(pid), !Self.systemZoomUsesControl else { return false }
        // A slow app must not keep zooming long after the wheel has stopped.
        guard pending < 3 else { return true }
        pending += 1
        let plusKeys = Self.shiftedPlusKeys()
        queue.async { [self] in
            defer { DispatchQueue.main.async { self.pending -= 1 } }
            // An app that does not answer loses the notch, but is asked again next time.
            guard let bar: AXUIElement = Self.value(AXUIElementCreateApplication(pid), kAXMenuBarAttribute) else { return }
            guard let items = commands(of: pid, under: bar, plusKeys) else {
                // Nothing to press: hand the notch back, in case the app zooms on it itself.
                DispatchQueue.main.async {
                    self.appsWithoutZoom.insert(pid)
                    fallback.post(tap: .cgSessionEventTap)
                }
                return
            }
            AXUIElementPerformAction(direction > 0 ? items.zoomIn : items.zoomOut, kAXPressAction as CFString)
        }
        return true
    }

    /// The zoom commands of an app, read from its menus every time: an app may
    /// rebuild them, and the old items still accept a press but no longer zoom.
    /// Only the place of the menu is remembered. Runs on `queue`.
    private func commands(of pid: pid_t, under bar: AXUIElement, _ plusKeys: Set<String>) -> Items? {
        switch paths[pid] {
        case .some(.none):
            return nil
        case .some(.some(let path)):
            // Each index after the first picks an entry of the menu under the one before.
            let owner = path.dropFirst().reduce(Self.children(bar)[safe: path[0]]) { owner, index in
                owner.flatMap { Self.children($0).first }.flatMap { Self.children($0)[safe: index] }
            }
            if let owner, let items = Self.pair(in: Self.children(owner).first.map(Self.children) ?? [], plusKeys) {
                return items
            }
        case .none:
            break
        }
        let found = Self.search(bar, plusKeys)
        paths.updateValue(found?.path, forKey: pid)
        return found?.items
    }

    /// The screen zoom in Accessibility settings, when it is bound to Control + wheel.
    private static var systemZoomUsesControl: Bool {
        let domain = "com.apple.universalaccess" as CFString
        return CFPreferencesGetAppBooleanValue("closeViewScrollWheelToggle" as CFString, domain, nil)
            && CFPreferencesGetAppIntegerValue("closeViewScrollWheelModifiersInt" as CFString, domain, nil)
                == Int(CGEventFlags.maskControl.rawValue)
    }

    /// Prints the commands Control + wheel would press in each running app, to
    /// check the menu search without pressing anything.
    static func report() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1)
        print("Accessibility access:", AXIsProcessTrusted())
        let label = { (item: AXUIElement) -> String in
            let title: String = value(item, kAXTitleAttribute) ?? "?"
            let key: String = value(item, kAXMenuItemCmdCharAttribute) ?? "?"
            let modifiers: UInt32 = value(item, kAXMenuItemCmdModifiersAttribute) ?? 0
            return "\(title) \(modifiers == 0 ? "" : "⇧")⌘\(key)"
        }
        let plusKeys = shiftedPlusKeys()
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        // Off the main thread, as the real search runs.
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            for app in apps {
                let id = app.bundleIdentifier ?? "?"
                let pair = find(in: app.processIdentifier, plusKeys: plusKeys).map { "\(label($0.zoomIn)) / \(label($0.zoomOut))" }
                print(id, "→", pair ?? "none")
            }
            done.signal()
        }
        done.wait()
    }

    // MARK: - Menu search

    /// `plusKeys` are the keys that type + or = with Shift on the current layout.
    static func find(in pid: pid_t, plusKeys: Set<String>) -> Items? {
        guard let bar: AXUIElement = value(AXUIElementCreateApplication(pid), kAXMenuBarAttribute) else { return nil }
        return search(bar, plusKeys)?.items
    }

    private static func search(_ bar: AXUIElement, _ plusKeys: Set<String>) -> (items: Items, path: [Int])? {
        // The first title is the Apple menu.
        for (index, title) in children(bar).enumerated().dropFirst() {
            if let found = search(under: title, plusKeys, depth: 3) { return (found.items, [index] + found.path) }
        }
        return nil
    }

    /// Looks in the menu under a menu bar title or menu item, then in its submenus.
    /// The path leads from that menu down to the one with the commands.
    private static func search(under owner: AXUIElement, _ plusKeys: Set<String>, depth: Int) -> (items: Items, path: [Int])? {
        guard depth > 0, let menu = children(owner).first else { return nil }
        let entries = children(menu)
        if let items = pair(in: entries, plusKeys) { return (items, []) }
        for (index, entry) in entries.enumerated() {
            if let found = search(under: entry, plusKeys, depth: depth - 1) { return (found.items, [index] + found.path) }
        }
        return nil
    }

    /// The Zoom In and Zoom Out commands among the entries of one menu.
    private static func pair(in entries: [AXUIElement], _ plusKeys: Set<String>) -> Items? {
        // The shortcut of each entry: its key and whether it needs Shift. The key is
        // "" if there is no shortcut, or it is not ⌘ with at most Shift.
        let shortcuts = entries.map { entry -> (key: String, shift: Bool) in
            let key: String = value(entry, kAXMenuItemCmdCharAttribute) ?? ""
            let modifiers: UInt32 = value(entry, kAXMenuItemCmdModifiersAttribute) ?? 0
            let shift = modifiers == AXMenuItemModifiers.shift.rawValue
            return (modifiers == 0 || shift ? key : "", shift)
        }
        let plain = shortcuts.map { $0.shift ? "" : $0.key }
        // An Edit or Font menu changes the document: ⌘- there deletes or shrinks the selection.
        let edits = plain.contains("C") && plain.contains("V") || plain.contains("B") && plain.contains("U")
        guard !edits, let out = plain.firstIndex(of: "-") else { return nil }
        let near = [out - 1, out + 1, out - 2, out + 2].filter(entries.indices.contains)
        // Zoom In is on ⌘+ or ⌘=, however the app spells that. Where those need
        // Shift, AppKit moves it to another punctuation key, and other apps show
        // the Shift; both are only trusted next to Zoom Out.
        let zoomIn = shortcuts.firstIndex { $0.key == "+" || $0.key == "=" }
            ?? near.first { plain[$0].count == 1 && plain[$0].allSatisfy { $0.isPunctuation || $0.isSymbol } }
            ?? near.first { shortcuts[$0].shift && plusKeys.contains(shortcuts[$0].key) }
        return zoomIn.map { Items(zoomIn: entries[$0], zoomOut: entries[out]) }
    }

    /// The keys that type + or = when Shift is held, as menus name them. Main thread only.
    static func shiftedPlusKeys() -> Set<String> {
        let source = TISCopyCurrentKeyboardLayoutInputSource().takeRetainedValue()
        guard let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return [] }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        return data.withUnsafeBytes { bytes in
            let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress!
            let typed = { (key: UInt16, modifiers: Int) -> String in
                var dead: UInt32 = 0, length = 0
                var characters = [UniChar](repeating: 0, count: 4)
                UCKeyTranslate(layout, key, UInt16(kUCKeyActionDown), UInt32(modifiers >> 8) & 0xFF, UInt32(LMGetKbdType()),
                               OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &length, &characters)
                return String(utf16CodeUnits: characters, count: length)
            }
            return Set((0..<128).filter { ["+", "="].contains(typed($0, shiftKey)) }.map { typed($0, 0).uppercased() })
        }
    }

    private static func children(_ element: AXUIElement) -> [AXUIElement] {
        value(element, kAXChildrenAttribute) ?? []
    }

    private static func value<T>(_ element: AXUIElement, _ attribute: String) -> T? {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? T
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
