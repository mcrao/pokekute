import CoreGraphics
import Foundation
import PokekuteCore

/// Permission-free activity probe based on public `CGEventSource` idle ages.
///
/// Only "how many seconds ago" timestamps are read. No key codes, characters, or pointer
/// coordinates are ever inspected, stored, or logged.
struct SystemActivityProbe: ActivityProbing {
    func sample() -> ActivitySample {
        let source = CGEventSourceStateID.combinedSessionState
        let keyboardAge = CGEventSource.secondsSinceLastEventType(source, eventType: .keyDown)
        let clickAges = [
            CGEventSource.secondsSinceLastEventType(source, eventType: .leftMouseDown),
            CGEventSource.secondsSinceLastEventType(source, eventType: .rightMouseDown),
            CGEventSource.secondsSinceLastEventType(source, eventType: .otherMouseDown),
        ]
        let validClickAges = clickAges.filter { $0.isFinite && $0 >= 0 }
        return ActivitySample(
            keyboardAge: sanitize(keyboardAge),
            mouseClickAge: validClickAges.min().flatMap(sanitize)
        )
    }

    private func sanitize(_ age: TimeInterval) -> TimeInterval? {
        guard age.isFinite, age >= 0 else { return nil }
        return age
    }
}
