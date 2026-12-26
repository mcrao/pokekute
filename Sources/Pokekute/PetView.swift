import AppKit
import CoreGraphics

/// Layer-backed view that shows one pixel-art frame with nearest-neighbour scaling and handles
/// dragging only on the opaque pixels of the current frame.
@MainActor
final class PetView: NSView {
    var onDragBegan: (() -> Void)?
    /// Called with the proposed window origin in screen coordinates as the pointer drags.
    var onDragMoved: ((CGPoint) -> Void)?
    var onDragEnded: (() -> Void)?
    /// Called on mouse-up only when the pointer stayed within click slop, so dragging stays silent.
    var onClick: (() -> Void)?

    var image: CGImage? {
        didSet {
            applyImage()
            rebuildOpaqueMask()
        }
    }

    private var opaqueMask: (width: Int, height: Int, pixels: [Bool])?
    private var dragStartMouse: NSPoint?
    private var dragStartOrigin: NSPoint?
    private var didDrag = false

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
    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // `point` arrives in the superview's coordinates; a content view's superview is the window frame.
        let local = superview.map { convert(point, from: $0) } ?? convert(point, from: nil)
        return isOpaque(at: local) ? self : nil
    }

    /// True when `point` (view coordinates, bottom-left origin) lands on a non-transparent art pixel.
    func isOpaque(at point: NSPoint) -> Bool {
        guard let mask = opaqueMask, bounds.width > 0, bounds.height > 0 else { return false }
        let unitX = point.x / bounds.width
        let unitY = 1 - point.y / bounds.height
        guard unitX >= 0, unitX < 1, unitY >= 0, unitY < 1 else { return false }
        let pixelX = min(mask.width - 1, max(0, Int(unitX * CGFloat(mask.width))))
        let pixelY = min(mask.height - 1, max(0, Int(unitY * CGFloat(mask.height))))
        return mask.pixels[pixelY * mask.width + pixelX]
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        dragStartMouse = NSEvent.mouseLocation
        dragStartOrigin = window.frame.origin
        didDrag = false
        onDragBegan?()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let startMouse = dragStartMouse, let startOrigin = dragStartOrigin else { return }
        let current = NSEvent.mouseLocation
        let dx = current.x - startMouse.x
        let dy = current.y - startMouse.y
        if hypot(dx, dy) > 4 {
            didDrag = true
        }
        let proposed = CGPoint(x: startOrigin.x + dx, y: startOrigin.y + dy)
        onDragMoved?(proposed)
    }

    override func mouseUp(with event: NSEvent) {
        guard dragStartMouse != nil else { return }
        let wasClick = !didDrag
        dragStartMouse = nil
        dragStartOrigin = nil
        didDrag = false
        onDragEnded?()
        if wasClick {
            onClick?()
        }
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

    /// Samples the alpha channel once per frame so hover and click-through tests are cheap.
    private func rebuildOpaqueMask() {
        guard let image,
              image.bitsPerPixel == 32,
              let data = image.dataProvider?.data else {
            opaqueMask = nil
            return
        }
        let length = CFDataGetLength(data)
        guard let bytes = CFDataGetBytePtr(data) else {
            opaqueMask = nil
            return
        }
        let width = image.width
        let height = image.height
        var pixels = [Bool](repeating: false, count: width * height)
        for y in 0..<height {
            let rowOffset = y * image.bytesPerRow
            for x in 0..<width {
                let alphaOffset = rowOffset + x * 4 + 3
                if alphaOffset < length {
                    pixels[y * width + x] = bytes[alphaOffset] > 0
                }
            }
        }
        opaqueMask = (width, height, pixels)
    }
}
