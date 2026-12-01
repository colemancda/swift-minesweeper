/// Measures play time. Stopping and starting again adds up the running stretches, so pausing is exact.
///
/// Instants are passed in, so the clock can be tested without waiting.
public struct GameClock: Hashable, Sendable {

    /// Time from earlier running stretches.
    public private(set) var accumulated: Duration = .zero

    /// When the current running stretch began, or `nil` while stopped.
    public private(set) var startedAt: ContinuousClock.Instant?

    public init() {}

    public var isRunning: Bool { startedAt != nil }

    /// Starts or resumes. Does nothing if already running.
    public mutating func start(at now: ContinuousClock.Instant = .now) {
        guard startedAt == nil else { return }
        startedAt = now
    }

    /// Stops or pauses, keeping the time so far. Does nothing if already stopped.
    public mutating func stop(at now: ContinuousClock.Instant = .now) {
        guard let startedAt else { return }
        accumulated += startedAt.duration(to: now)
        self.startedAt = nil
    }

    /// Adds time without running, for example a penalty for using a hint.
    public mutating func add(_ duration: Duration) {
        accumulated += duration
    }

    /// Stops and clears the time.
    public mutating func reset() {
        accumulated = .zero
        startedAt = nil
    }

    /// Total running time up to `now`.
    public func elapsed(at now: ContinuousClock.Instant = .now) -> Duration {
        guard let startedAt else { return accumulated }
        return accumulated + startedAt.duration(to: now)
    }
}
