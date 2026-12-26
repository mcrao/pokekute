import AppKit
import CoreGraphics
import PokekuteCore

/// Owns the transparent pet panel and the optional simulated-island pill panel.
@MainActor
final class OverlayController {
    // Internal so the app test target can verify window flags and geometry without a screen capture.
    let petPanel: PetPanel
    let pillPanel: PetPanel
    let petView: PetView
    private let pillView: NSView
    private var isShown = true
    private var hasPlacedPet = false
    private var currentImage: CGImage?
    private var isDragging = false

    /// Forwarded from the pet view so the app model owns the dragged position and clamping.
    var onDragBegan: (() -> Void)?
    var onDragMoved: ((CGPoint) -> Void)?
    var onDragEnded: (() -> Void)?
    var onClick: (() -> Void)?

    init() {
        let petLevel = NSWindow.Level.statusBar
        let pillLevel = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        let pet = Self.makePanel(level: petLevel)
        let pill = Self.makePanel(level: pillLevel)
        let view = PetView(frame: .zero)
        view.autoresizingMask = [.width, .height]
        pet.contentView = view

        let pillBackground = NSView(frame: .zero)
        pillBackground.wantsLayer = true
        pillBackground.layer?.backgroundColor = NSColor.black.cgColor
        pillBackground.layer?.isOpaque = false
        pillBackground.autoresizingMask = [.width, .height]
        pill.contentView = pillBackground

        petPanel = pet
        pillPanel = pill
        petView = view
        pillView = pillBackground
        setCollectionBehavior(showsOverFullScreen: false)
        view.onDragBegan = { [weak self] in
            guard let self else { return }
            self.isDragging = true
            self.petPanel.ignoresMouseEvents = false
            self.onDragBegan?()
        }
        view.onDragMoved = { [weak self] origin in
            self?.onDragMoved?(origin)
        }
        view.onDragEnded = { [weak self] in
            guard let self else { return }
            self.isDragging = false
            self.onDragEnded?()
            self.updateMouseInteractivity()
        }
        view.onClick = { [weak self] in
            self?.onClick?()
        }
    }

    func setCollectionBehavior(showsOverFullScreen: Bool) {
        var behavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        if showsOverFullScreen {
            behavior.insert(.fullScreenAuxiliary)
        }
        petPanel.collectionBehavior = behavior
        pillPanel.collectionBehavior = behavior
        if isShown && hasPlacedPet && !petPanel.isVisible {
            petPanel.orderFrontRegardless()
        }
    }

    func setVisible(_ visible: Bool) {
        isShown = visible
        if visible {
            if hasPlacedPet {
                petPanel.orderFrontRegardless()
                updateMouseInteractivity()
            }
        } else {
            petPanel.orderOut(nil)
            pillPanel.orderOut(nil)
            petPanel.ignoresMouseEvents = true
        }
    }

    /// Moves and redraws the pet window. The frame is in global AppKit screen coordinates.
    func showPet(frame: CGRect, image: CGImage?) {
        if currentImage !== image {
            currentImage = image
            petView.image = image
        }
        if petPanel.frame != frame {
            petPanel.setFrame(frame, display: true)
        }
        hasPlacedPet = true
        if isShown && !petPanel.isVisible {
            petPanel.orderFrontRegardless()
        }
        updateMouseInteractivity()
    }

    private func updateMouseInteractivity() {
        updateMouseInteractivity(mouseLocation: NSEvent.mouseLocation)
    }

    /// Keeps the panel click-through everywhere except over the pet's opaque pixels, where a drag can start.
    /// Internal so tests can pass a synthetic cursor position instead of moving the real pointer.
    func updateMouseInteractivity(mouseLocation mouse: CGPoint) {
        guard isShown, hasPlacedPet, petPanel.isVisible else {
            petPanel.ignoresMouseEvents = true
            return
        }
        if isDragging {
            petPanel.ignoresMouseEvents = false
            return
        }
        guard petPanel.frame.contains(mouse) else {
            petPanel.ignoresMouseEvents = true
            return
        }
        let windowPoint = petPanel.convertPoint(fromScreen: mouse)
        let viewPoint = petView.convert(windowPoint, from: nil)
        petPanel.ignoresMouseEvents = !petView.isOpaque(at: viewPoint)
    }

    /// Shows the simulated black pill on displays without a hardware notch and hides it otherwise.
    /// The pill panel sits one level above the pet so the pet passes behind it during travel.
    func syncPill(screen: ScreenInfo, visible: Bool) {
        let shouldShow = visible && !screen.hasNotch && isShown && hasPlacedPet
        guard shouldShow else {
            if pillPanel.isVisible {
                pillPanel.orderOut(nil)
            }
            return
        }
        let frame = screen.islandRect
        if pillPanel.frame != frame {
            pillPanel.setFrame(frame, display: true)
        }
        pillView.layer?.cornerRadius = frame.height / 2
        if !pillPanel.isVisible {
            pillPanel.orderFrontRegardless()
        }
    }

    func hideAll() {
        petPanel.orderOut(nil)
        pillPanel.orderOut(nil)
        petPanel.ignoresMouseEvents = true
    }

    private static func makePanel(level: NSWindow.Level) -> PetPanel {
        let panel = PetPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = level
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.acceptsMouseMovedEvents = false
        panel.animationBehavior = .none
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        return panel
    }
}
