import Foundation

/// Seam around the login-item registration API so the app can report failures without touching
/// saved preferences.
@MainActor
protocol LoginItemControlling: AnyObject {
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool) throws
}
