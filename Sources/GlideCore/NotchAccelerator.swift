import Foundation

/// Turns the time between wheel notches into a distance multiplier: slow
/// scrolling stays precise, fast spinning covers more ground.
public struct NotchAccelerator {
    private static let slowRate = 8.0   // notches/s: no acceleration below this
    private static let fastRate = 40.0  // notches/s: full acceleration above this
    private static let gestureGap = 0.2 // seconds: a longer pause starts afresh

    private var lastTime: Double?
    private var lastDirection = 0
    private var rate = 0.0

    public init() {}

    /// `strength` 0 disables acceleration; the maximum multiplier is 1 + strength.
    public mutating func multiplier(at time: Double, direction: Int, strength: Double) -> Double {
        defer {
            lastTime = time
            lastDirection = direction
        }
        guard let lastTime, direction == lastDirection, time - lastTime < Self.gestureGap else {
            rate = 0
            return 1
        }
        let instant = min(1 / max(time - lastTime, 0.001), Self.fastRate)
        rate += (instant - rate) * 0.4
        let amount = (rate - Self.slowRate) / (Self.fastRate - Self.slowRate)
        return 1 + strength * min(max(amount, 0), 1)
    }
}
