import Testing
@testable import MinesweeperEngine

@Suite struct GameClockTests {

    private let t0 = ContinuousClock.now

    private func at(_ seconds: Double) -> ContinuousClock.Instant {
        t0.advanced(by: .milliseconds(Int(seconds * 1000)))
    }

    @Test func startsStopped() {
        let clock = GameClock()
        #expect(!clock.isRunning)
        #expect(clock.elapsed(at: at(10)) == .zero)
    }

    @Test func measuresRunningTime() {
        var clock = GameClock()
        clock.start(at: at(0))
        #expect(clock.isRunning)
        #expect(clock.elapsed(at: at(2.5)) == .milliseconds(2500))
    }

    @Test func pausingKeepsTimeAndExcludesThePause() {
        var clock = GameClock()
        clock.start(at: at(0))
        clock.stop(at: at(3))
        #expect(clock.elapsed(at: at(100)) == .seconds(3))
        clock.start(at: at(100))
        #expect(clock.elapsed(at: at(104)) == .seconds(7))
    }

    @Test func repeatedStartAndStopAreIgnored() {
        var clock = GameClock()
        clock.start(at: at(0))
        clock.start(at: at(5))
        clock.stop(at: at(10))
        clock.stop(at: at(20))
        #expect(clock.elapsed(at: at(30)) == .seconds(10))
    }

    @Test func resetClearsEverything() {
        var clock = GameClock()
        clock.start(at: at(0))
        clock.reset()
        #expect(!clock.isRunning)
        #expect(clock.elapsed(at: at(5)) == .zero)
    }
}
