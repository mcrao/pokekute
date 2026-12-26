import Foundation

/// User-facing failures from login-item registration.
enum LoginItemError: LocalizedError, Equatable {
    case registrationFailed(String)
    case approvalRequired
    case notRegistered

    var errorDescription: String? {
        switch self {
        case .registrationFailed(let detail):
            return "Could not update Launch at Login: \(detail)"
        case .approvalRequired:
            return "Approve Pokekute in System Settings › General › Login Items to finish enabling Launch at Login."
        case .notRegistered:
            return "Pokekute could not register as a login item. Move Pokekute.app to Applications and try again."
        }
    }
}
