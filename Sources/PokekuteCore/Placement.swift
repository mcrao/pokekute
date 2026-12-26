import CoreGraphics
import Foundation

public struct Placement: Equatable, Sendable {
    public let screenID: UInt32
    public let perch: Perch
    /// Square frame of the pet window in screen coordinates (origin bottom-left).
    public let petFrame: CGRect
    /// Simulated pill rectangle drawn above the pet on displays without a notch; nil otherwise.
    public let islandFrame: CGRect?
    /// Window y-origin when the pet hangs from the top edge.
    public let topEdgeY: CGFloat
    public let screenFrame: CGRect

    public init(screenID: UInt32, perch: Perch, petFrame: CGRect, islandFrame: CGRect?, topEdgeY: CGFloat, screenFrame: CGRect) {
        self.screenID = screenID
        self.perch = perch
        self.petFrame = petFrame
        self.islandFrame = islandFrame
        self.topEdgeY = topEdgeY
        self.screenFrame = screenFrame
    }

    public var origin: CGPoint { petFrame.origin }
}
