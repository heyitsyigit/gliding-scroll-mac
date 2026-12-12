import Foundation

/// Animates one scroll axis towards a moving target with a critically damped
/// spring. The closed-form solution is used, so motion does not depend on the
/// display's refresh rate.
public struct GlideAxis {
    /// Distance still to travel, in pixels.
    public private(set) var remaining = 0.0
    private var velocity = 0.0
    /// Distance travelled but not yet emitted, because events carry whole pixels.
    private var fraction = 0.0

    public init() {}

    public var isActive: Bool { remaining != 0 }

    public mutating func add(_ distance: Double) {
        guard distance != 0 else { return }
        // Reversing the wheel should respond at once, not finish the old glide.
        if remaining * distance < 0 { stop() }
        remaining += distance
    }

    public mutating func stop() {
        remaining = 0
        velocity = 0
        fraction = 0
    }

    /// Advances by `dt` seconds and returns the whole pixels to scroll.
    /// `stiffness` is the spring's angular frequency; higher settles faster.
    public mutating func advance(by dt: Double, stiffness: Double) -> Int {
        guard isActive, dt > 0 else { return 0 }
        let b = velocity - stiffness * remaining
        let decay = exp(-stiffness * dt)
        let next = (remaining - b * dt) * decay
        velocity = (b + stiffness * (remaining - b * dt)) * decay

        if abs(next) < 0.5 {
            let last = Int((fraction + remaining).rounded())
            stop()
            return last
        }
        fraction += remaining - next
        remaining = next
        let whole = fraction.rounded(.towardZero)
        fraction -= whole
        return Int(whole)
    }
}
