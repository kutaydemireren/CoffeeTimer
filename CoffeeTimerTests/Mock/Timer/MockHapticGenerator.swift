//
//  MockHapticGenerator.swift
//  CoffeeTimerTests
//

@testable import CoffeeTimer

/// Records haptic requests instead of playing the click sound and the haptic,
/// so tests never wait on the simulator's audio output.
final class MockHapticGenerator: HapticGenerator {
    private(set) var heavyCallCount = 0
    private(set) var mediumCallCount = 0

    func heavy() {
        heavyCallCount += 1
    }

    func medium() {
        mediumCallCount += 1
    }
}
