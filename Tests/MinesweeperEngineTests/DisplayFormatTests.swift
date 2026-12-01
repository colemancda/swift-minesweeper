import Testing
@testable import MinesweeperEngine

@Suite struct DisplayFormatTests {

    @Test(arguments: [
        (0.0, "000"), (0.9, "000"), (7, "007"), (42.6, "042"), (999, "999"), (5000, "999"),
    ])
    func secondsFormat(seconds: Double, expected: String) {
        #expect(TimerFormat.seconds.text(for: .milliseconds(Int(seconds * 1000))) == expected)
    }

    @Test(arguments: [
        (0, "0:00"), (9, "0:09"), (65, "1:05"), (600, "10:00"), (5999, "99:59"), (10_000, "99:59"),
    ])
    func minutesSecondsFormat(seconds: Int, expected: String) {
        #expect(TimerFormat.minutesSeconds.text(for: .seconds(seconds)) == expected)
    }

    @Test(arguments: [
        (10, "010"), (0, "000"), (99, "099"), (999, "999"), (1500, "999"),
        (-1, "-01"), (-12, "-12"), (-150, "-99"),
    ])
    func mineCounter(value: Int, expected: String) {
        #expect(mineCounterText(value) == expected)
    }
}
