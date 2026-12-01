/// How the timer is shown.
public enum TimerFormat: String, CaseIterable, Hashable, Sendable, Codable {

    /// Whole seconds as three digits, stopping at 999, like the classic counter.
    case seconds

    /// Minutes and seconds, stopping at 99:59.
    case minutesSeconds

    public func text(for duration: Duration) -> String {
        let seconds = max(0, Int(duration.components.seconds))
        switch self {
        case .seconds:
            return threeDigits(min(seconds, 999))
        case .minutesSeconds:
            let capped = min(seconds, 99 * 60 + 59)
            let remainder = capped % 60
            return "\(capped / 60):\(remainder < 10 ? "0" : "")\(remainder)"
        }
    }
}

/// The mine counter's text: three characters, with a leading minus when too many flags are placed.
///
/// Values are clamped to -99…999.
public func mineCounterText(_ value: Int) -> String {
    if value < 0 {
        let magnitude = min(-value, 99)
        return "-" + (magnitude < 10 ? "0" : "") + "\(magnitude)"
    }
    return threeDigits(min(value, 999))
}

private func threeDigits(_ value: Int) -> String {
    let text = String(value)
    return String(repeating: "0", count: max(0, 3 - text.count)) + text
}
