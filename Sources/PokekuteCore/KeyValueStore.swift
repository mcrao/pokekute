import CoreGraphics
import Foundation

/// Tiny persistence seam: `UserDefaults` in the app, in-memory in tests.
public protocol KeyValueStore {
    func data(forKey defaultName: String) -> Data?
    func set(_ value: Data?, forKey defaultName: String)
}
