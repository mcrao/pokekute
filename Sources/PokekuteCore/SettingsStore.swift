import CoreGraphics
import Foundation

public struct SettingsStore {
    public static let storageKey = "pokekute.settings.v1"

    private let store: KeyValueStore

    public init(store: KeyValueStore) {
        self.store = store
    }

    public func load() -> PokekuteSettings {
        guard let data = store.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode(PokekuteSettings.self, from: data) else {
            return PokekuteSettings()
        }
        return decoded
    }

    public func save(_ settings: PokekuteSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        store.set(data, forKey: Self.storageKey)
    }

    public func reset() {
        store.set(nil, forKey: Self.storageKey)
    }
}
