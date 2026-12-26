import Foundation

/// A permission-free snapshot of how long ago keyboard and mouse-button activity happened.
/// `nil` means the probe could not provide that value.
public struct ActivitySample: Equatable, Sendable {
    public var keyboardAge: TimeInterval?
    public var mouseClickAge: TimeInterval?

    public init(keyboardAge: TimeInterval?, mouseClickAge: TimeInterval?) {
        self.keyboardAge = keyboardAge
        self.mouseClickAge = mouseClickAge
    }

    public static let unavailable = ActivitySample(keyboardAge: nil, mouseClickAge: nil)
}
