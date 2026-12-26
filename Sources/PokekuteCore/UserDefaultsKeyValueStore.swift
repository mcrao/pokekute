import CoreGraphics
import Foundation

public final class UserDefaultsKeyValueStore: KeyValueStore {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func data(forKey defaultName: String) -> Data? {
        defaults.data(forKey: defaultName)
    }

    public func set(_ value: Data?, forKey defaultName: String) {
        if let value {
            defaults.set(value, forKey: defaultName)
        } else {
            defaults.removeObject(forKey: defaultName)
        }
    }
}
