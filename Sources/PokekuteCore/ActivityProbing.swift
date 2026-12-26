import Foundation

/// OS-facing seam. Adapters report event ages; they never expose key codes or coordinates.
public protocol ActivityProbing {
    func sample() -> ActivitySample
}
