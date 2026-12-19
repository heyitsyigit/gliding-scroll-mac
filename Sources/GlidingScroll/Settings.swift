import Foundation

struct Preset {
    let title: String
    let value: Double
}

/// User preferences, stored in UserDefaults.
final class Settings {
    static let stepPresets = [
        Preset(title: "Small", value: 60), Preset(title: "Medium", value: 90), Preset(title: "Large", value: 130),
    ]
    /// Spring stiffness: lower values glide for longer.
    static let smoothnessPresets = [
        Preset(title: "Snappy", value: 30), Preset(title: "Balanced", value: 20), Preset(title: "Silky", value: 12),
    ]
    static let accelerationPresets = [
        Preset(title: "Off", value: 0), Preset(title: "Medium", value: 2), Preset(title: "High", value: 4),
    ]

    private let defaults = UserDefaults.standard

    init() {
        defaults.register(defaults: ["enabled": true, "step": 90.0, "stiffness": 20.0, "acceleration": 2.0])
    }

    var enabled: Bool {
        get { defaults.bool(forKey: "enabled") }
        set { defaults.set(newValue, forKey: "enabled") }
    }
    /// Control + wheel zooms the front app instead of passing through.
    var controlZoom: Bool {
        get { defaults.bool(forKey: "controlZoom") }
        set { defaults.set(newValue, forKey: "controlZoom") }
    }
    /// Pixels per wheel notch.
    var step: Double {
        get { max(defaults.double(forKey: "step"), 1) }
        set { defaults.set(newValue, forKey: "step") }
    }
    var stiffness: Double {
        get { max(defaults.double(forKey: "stiffness"), 1) }
        set { defaults.set(newValue, forKey: "stiffness") }
    }
    var acceleration: Double {
        get { max(defaults.double(forKey: "acceleration"), 0) }
        set { defaults.set(newValue, forKey: "acceleration") }
    }
    var excludedApps: Set<String> {
        get { Set(defaults.stringArray(forKey: "excludedApps") ?? []) }
        set { defaults.set(newValue.sorted(), forKey: "excludedApps") }
    }
}
