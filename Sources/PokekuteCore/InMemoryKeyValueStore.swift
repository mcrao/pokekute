import CoreGraphics
import Foundation

public final class InMemoryKeyValueStore: KeyValueStore {
    private var storage: [String: Data] = [:]

    public init() {}

    public func data(forKey defaultName: String) -> Data? {
        storage[defaultName]
    }

    public func set(_ value: Data?, forKey defaultName: String) {
        storage[defaultName] = value
    }
}
