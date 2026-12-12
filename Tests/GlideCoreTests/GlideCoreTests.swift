import Testing
@testable import GlideCore

private func run(_ axis: inout GlideAxis, fps: Double, stiffness: Double = 20) -> [Int] {
    var steps: [Int] = []
    while axis.isActive && steps.count < 10_000 {
        steps.append(axis.advance(by: 1 / fps, stiffness: stiffness))
    }
    return steps
}

@Test(arguments: [60.0, 120, 165], [90.0, -90, 1, 1234.4])
func travelsExactDistanceWithoutOvershoot(fps: Double, distance: Double) {
    var axis = GlideAxis()
    axis.add(distance)
    let steps = run(&axis, fps: fps)
    #expect(steps.reduce(0, +) == Int(distance.rounded()))
    #expect(steps.allSatisfy { Double($0) * distance >= 0 })
    #expect(steps.count < Int(fps))
}

@Test func motionIsIndependentOfRefreshRate() {
    var slow = GlideAxis(), fast = GlideAxis()
    slow.add(500)
    fast.add(500)
    for _ in 0..<6 { _ = slow.advance(by: 1 / 60, stiffness: 20) }
    for _ in 0..<12 { _ = fast.advance(by: 1 / 120, stiffness: 20) }
    #expect(abs(slow.remaining - fast.remaining) < 0.001)
}

@Test func startsGently() {
    var axis = GlideAxis()
    axis.add(900)
    let steps = run(&axis, fps: 165)
    #expect(steps[0] < steps.max()! / 2)
}

@Test func addingMidGlideKeepsTotal() {
    var axis = GlideAxis()
    axis.add(90)
    var total = 0
    for _ in 0..<10 { total += axis.advance(by: 1 / 165, stiffness: 20) }
    axis.add(90)
    total += run(&axis, fps: 165).reduce(0, +)
    #expect(total == 180)
}

@Test func reversingRespondsImmediately() {
    var axis = GlideAxis()
    axis.add(500)
    for _ in 0..<10 { _ = axis.advance(by: 1 / 165, stiffness: 20) }
    axis.add(-90)
    let steps = run(&axis, fps: 165)
    #expect(steps.allSatisfy { $0 <= 0 })
    #expect(steps.reduce(0, +) == -90)
}

@Test func acceleration() {
    var slow = NotchAccelerator(), fast = NotchAccelerator(), off = NotchAccelerator()
    var s = 0.0, f = 0.0, o = 0.0
    for i in 0..<20 {
        s = slow.multiplier(at: Double(i) * 0.15, direction: 1, strength: 2)
        f = fast.multiplier(at: Double(i) * 0.02, direction: 1, strength: 2)
        o = off.multiplier(at: Double(i) * 0.02, direction: 1, strength: 0)
    }
    #expect(s == 1)
    #expect(f > 2.5 && f <= 3)
    #expect(o == 1)
    #expect(fast.multiplier(at: 0.4, direction: -1, strength: 2) == 1)
}
