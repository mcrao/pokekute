import Foundation
@testable import Pokekute

/// Scripted `LoginItemControlling` adapter that can fail or ignore enable requests.
@MainActor
final class FakeLoginItemController: LoginItemControlling {
    var isEnabled = false
    var failure: Error?
    var ignoresEnableRequest = false
    private(set) var requests: [Bool] = []

    func setEnabled(_ enabled: Bool) throws {
        requests.append(enabled)
        if let failure {
            throw failure
        }
        if !ignoresEnableRequest {
            isEnabled = enabled
        }
    }
}
