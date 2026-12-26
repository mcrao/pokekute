import AppKit
import CoreGraphics

/// Layer-backed view that shows one pixel-art frame with nearest-neighbour scaling.
@MainActor
final class PetView: NSView {
    var image: CGImage? {
        didSet {
            applyImage()
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        configureLayer()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        return nil
    }

    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        configureLayer()
        updateBackingScale()
        applyImage()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateBackingScale()
    }

    private func updateBackingScale() {
        layer?.contentsScale = window?.backingScaleFactor ?? 2
    }

    private func configureLayer() {
        guard let layer else { return }
        layer.backgroundColor = NSColor.clear.cgColor
        layer.isOpaque = false
        layer.contentsGravity = .resize
        layer.magnificationFilter = .nearest
        layer.minificationFilter = .nearest
        layer.actions = [
            "contents": NSNull(),
            "bounds": NSNull(),
            "position": NSNull(),
            "contentsScale": NSNull(),
        ]
    }

    private func applyImage() {
        layer?.contents = image
    }
}
