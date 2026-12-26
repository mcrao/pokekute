import Foundation
import PokekuteCore

/// Scripted `ActivityProbing` adapter for deterministic app-model tests.
final class FakeActivityProbe: ActivityProbing {
    var sampleValue = ActivitySample(keyboardAge: nil, mouseClickAge: nil)

    func sample() -> ActivitySample {
        sampleValue
    }
}
