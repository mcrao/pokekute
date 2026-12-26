import Foundation
import ServiceManagement

/// `SMAppService.mainApp` adapter. Every failure is surfaced as a typed error for the settings UI.
@MainActor
final class LoginItemController: LoginItemControlling {
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) throws {
        let service = SMAppService.mainApp
        do {
            if enabled {
                if service.status != .enabled {
                    try service.register()
                }
                switch service.status {
                case .enabled:
                    return
                case .requiresApproval:
                    throw LoginItemError.approvalRequired
                default:
                    throw LoginItemError.notRegistered
                }
            } else {
                if service.status != .notRegistered && service.status != .notFound {
                    try service.unregister()
                }
            }
        } catch let error as LoginItemError {
            throw error
        } catch {
            throw LoginItemError.registrationFailed(error.localizedDescription)
        }
    }
}
