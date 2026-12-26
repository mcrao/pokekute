import AppKit
import CoreGraphics
import PokekuteCore
import Testing
@testable import Pokekute

@MainActor
@Suite struct OverlayControllerTests {
    @Test
    func testPetPanelIsBorderlessNonActivatingClickThroughAndOutOfFullScreenByDefault() {
        let overlay = OverlayController()
        defer { overlay.hideAll() }
        let pet = overlay.petPanel
        let pill = overlay.pillPanel

        XCTAssertEqual(pet.level, .statusBar)
        XCTAssertEqual(pill.level.rawValue, NSWindow.Level.statusBar.rawValue + 1)
        XCTAssertTrue(pet.styleMask.contains(.borderless))
        XCTAssertTrue(pet.styleMask.contains(.nonactivatingPanel))
        XCTAssertTrue(pet.isOpaque == false)
        XCTAssertEqual(pet.backgroundColor, .clear)
        XCTAssertTrue(pet.ignoresMouseEvents)
        XCTAssertFalse(pet.hasShadow)
        XCTAssertFalse(pet.canBecomeKey)
        XCTAssertFalse(pet.canBecomeMain)
        XCTAssertFalse(pill.canBecomeKey)

        for panel in [pet, pill] {
            let behavior = panel.collectionBehavior
            XCTAssertTrue(behavior.contains(.canJoinAllSpaces))
            XCTAssertTrue(behavior.contains(.stationary))
            XCTAssertTrue(behavior.contains(.ignoresCycle))
            XCTAssertFalse(behavior.contains(.fullScreenAuxiliary))
        }
    }

    @Test
    func testOptingIntoFullScreenAddsAuxiliaryBehaviorToBothPanels() {
        let overlay = OverlayController()
        defer { overlay.hideAll() }

        overlay.setCollectionBehavior(showsOverFullScreen: true)
        XCTAssertTrue(overlay.petPanel.collectionBehavior.contains(.fullScreenAuxiliary))
        XCTAssertTrue(overlay.pillPanel.collectionBehavior.contains(.fullScreenAuxiliary))

        overlay.setCollectionBehavior(showsOverFullScreen: false)
        XCTAssertFalse(overlay.petPanel.collectionBehavior.contains(.fullScreenAuxiliary))
        XCTAssertFalse(overlay.pillPanel.collectionBehavior.contains(.fullScreenAuxiliary))
        XCTAssertTrue(overlay.petPanel.collectionBehavior.contains(.canJoinAllSpaces))
    }

    @Test
    func testShowPetAndSimulatedPillVisibility() {
        let overlay = OverlayController()
        defer { overlay.hideAll() }
        let plainScreen = TestScreens.externalPlain()
        let frame = CGRect(x: 718, y: -378, width: 96, height: 96)

        overlay.showPet(frame: frame, image: nil)
        XCTAssertEqual(overlay.petPanel.frame, frame)
        XCTAssertTrue(overlay.petPanel.isVisible)
        XCTAssertFalse(overlay.pillPanel.isVisible, "The pill only appears when explicitly synced visible")

        overlay.syncPill(screen: plainScreen, visible: true)
        XCTAssertTrue(overlay.pillPanel.isVisible)
        XCTAssertEqual(overlay.pillPanel.frame, plainScreen.islandRect)
        XCTAssertEqual(overlay.pillPanel.contentView?.layer?.cornerRadius, plainScreen.islandRect.height / 2)

        overlay.syncPill(screen: plainScreen, visible: false)
        XCTAssertFalse(overlay.pillPanel.isVisible)

        overlay.syncPill(screen: plainScreen, visible: true)
        overlay.syncPill(screen: TestScreens.notchedBuiltIn(), visible: true)
        XCTAssertFalse(overlay.pillPanel.isVisible, "A hardware notch replaces the simulated pill")
    }

    @Test
    func testHidingThePetHidesBothPanelsAndShowingRestoresThePet() {
        let overlay = OverlayController()
        defer { overlay.hideAll() }
        let plainScreen = TestScreens.externalPlain()
        overlay.showPet(frame: CGRect(x: 10, y: 10, width: 96, height: 96), image: nil)
        overlay.syncPill(screen: plainScreen, visible: true)
        XCTAssertTrue(overlay.pillPanel.isVisible)

        overlay.setVisible(false)
        XCTAssertFalse(overlay.petPanel.isVisible)
        XCTAssertFalse(overlay.pillPanel.isVisible)
        overlay.syncPill(screen: plainScreen, visible: true)
        XCTAssertFalse(overlay.pillPanel.isVisible, "Hidden pet keeps its pill hidden")

        overlay.setVisible(true)
        XCTAssertTrue(overlay.petPanel.isVisible)
        overlay.syncPill(screen: plainScreen, visible: true)
        XCTAssertTrue(overlay.pillPanel.isVisible)

        overlay.hideAll()
        XCTAssertFalse(overlay.petPanel.isVisible)
        XCTAssertFalse(overlay.pillPanel.isVisible)
    }

    @Test
    func testPetViewUsesNearestNeighbourScalingAndIgnoresHitTesting() {
        let overlay = OverlayController()
        defer { overlay.hideAll() }
        overlay.showPet(frame: CGRect(x: 0, y: 0, width: 96, height: 96), image: nil)
        let view = try? #require(overlay.petPanel.contentView as? PetView)

        XCTAssertEqual(view?.layer?.magnificationFilter, .nearest)
        XCTAssertEqual(view?.layer?.minificationFilter, .nearest)
        XCTAssertEqual(view?.layer?.contentsGravity, .resize)
        XCTAssertFalse(view?.isOpaque ?? true)
        XCTAssertNil(view?.hitTest(CGPoint(x: 48, y: 48)))
        XCTAssertEqual(view?.layer?.contentsScale, overlay.petPanel.backingScaleFactor)
    }

    @Test
    func testPetViewClaimsOnlyOpaqueArtPixels() throws {
        let character = PikachuArt.character
        let frame = character.frames[character.resolvedClip(for: .idle).frameIndices[0]]
        let image = try #require(PixelRenderer.cgImage(for: frame, palette: character.palette))
        let container = NSView(frame: CGRect(x: 0, y: 0, width: 120, height: 120))
        let pet = PetView(frame: CGRect(x: 24, y: 24, width: 48, height: 48))
        pet.image = image
        container.addSubview(pet)
        defer { pet.removeFromSuperview() }

        XCTAssertTrue(pet.acceptsFirstMouse(for: nil))
        XCTAssertFalse(pet.acceptsFirstResponder)

        let opaqueIndex = try #require(frame.pixels.firstIndex { $0 != 0 })
        let opaqueLocal = NSPoint(
            x: CGFloat(opaqueIndex % 48) + 0.5,
            y: 48 - (CGFloat(opaqueIndex / 48) + 0.5)
        )
        XCTAssertTrue(pet.isOpaque(at: opaqueLocal))
        XCTAssertTrue(pet.hitTest(NSPoint(x: pet.frame.minX + opaqueLocal.x, y: pet.frame.minY + opaqueLocal.y)) === pet)

        let transparentIndex = try #require(frame.pixels.firstIndex { $0 == 0 })
        let transparentLocal = NSPoint(
            x: CGFloat(transparentIndex % 48) + 0.5,
            y: 48 - (CGFloat(transparentIndex / 48) + 0.5)
        )
        XCTAssertFalse(pet.isOpaque(at: transparentLocal))
        XCTAssertNil(pet.hitTest(NSPoint(
            x: pet.frame.minX + transparentLocal.x,
            y: pet.frame.minY + transparentLocal.y
        )))
        XCTAssertFalse(pet.isOpaque(at: NSPoint(x: -1, y: 10)))
        XCTAssertFalse(pet.isOpaque(at: NSPoint(x: 49, y: 10)))
    }

    @Test
    func testPetViewClickCallbackFiresOnMouseUpWithoutDrag() throws {
        _ = NSApplication.shared
        let overlay = OverlayController()
        defer { overlay.hideAll() }
        overlay.showPet(frame: CGRect(x: 100, y: 100, width: 72, height: 72), image: nil)
        var clicks = 0
        overlay.onClick = { clicks += 1 }
        func event(_ type: NSEvent.EventType) -> NSEvent? {
            NSEvent.mouseEvent(
                with: type,
                location: NSPoint(x: 36, y: 36),
                modifierFlags: [],
                timestamp: 0,
                windowNumber: overlay.petPanel.windowNumber,
                context: nil,
                eventNumber: 1,
                clickCount: 1,
                pressure: 1
            )
        }
        overlay.petView.mouseDown(with: try #require(event(.leftMouseDown)))
        XCTAssertEqual(clicks, 0, "A click sound waits for mouse-up")
        overlay.petView.mouseUp(with: try #require(event(.leftMouseUp)))
        XCTAssertEqual(clicks, 1)
    }

    @Test
    func testPanelAcceptsMouseOnlyOverOpaquePixelsOrDuringADrag() throws {
        let overlay = OverlayController()
        defer { overlay.hideAll() }
        let character = PikachuArt.character
        let frame = character.frames[character.resolvedClip(for: .idle).frameIndices[0]]
        let image = try #require(PixelRenderer.cgImage(for: frame, palette: character.palette))
        let petFrame = CGRect(x: 200, y: 200, width: 72, height: 72)
        overlay.showPet(frame: petFrame, image: image)

        let opaqueIndex = try #require(frame.pixels.firstIndex { $0 != 0 })
        let opaqueScreen = CGPoint(
            x: petFrame.minX + (CGFloat(opaqueIndex % 48) + 0.5) / 48 * petFrame.width,
            y: petFrame.minY + petFrame.height - (CGFloat(opaqueIndex / 48) + 0.5) / 48 * petFrame.height
        )
        let transparentIndex = try #require(frame.pixels.firstIndex { $0 == 0 })
        let transparentScreen = CGPoint(
            x: petFrame.minX + (CGFloat(transparentIndex % 48) + 0.5) / 48 * petFrame.width,
            y: petFrame.minY + petFrame.height - (CGFloat(transparentIndex / 48) + 0.5) / 48 * petFrame.height
        )

        overlay.updateMouseInteractivity(mouseLocation: opaqueScreen)
        XCTAssertFalse(overlay.petPanel.ignoresMouseEvents, "Opaque pet pixels accept drags")
        overlay.updateMouseInteractivity(mouseLocation: transparentScreen)
        XCTAssertTrue(overlay.petPanel.ignoresMouseEvents, "Transparent pixels stay click-through")
        overlay.updateMouseInteractivity(mouseLocation: CGPoint(x: 1000, y: 1000))
        XCTAssertTrue(overlay.petPanel.ignoresMouseEvents, "Outside the pet stays click-through")

        var began = 0
        var ended = 0
        var moved: [CGPoint] = []
        overlay.onDragBegan = { began += 1 }
        overlay.onDragMoved = { moved.append($0) }
        overlay.onDragEnded = { ended += 1 }
        overlay.petView.onDragBegan?()
        XCTAssertEqual(began, 1)
        XCTAssertFalse(overlay.petPanel.ignoresMouseEvents, "A drag keeps receiving events even away from opaque pixels")
        overlay.updateMouseInteractivity(mouseLocation: CGPoint(x: -500, y: -500))
        XCTAssertFalse(overlay.petPanel.ignoresMouseEvents)
        overlay.petView.onDragMoved?(CGPoint(x: 123, y: 456))
        XCTAssertEqual(moved, [CGPoint(x: 123, y: 456)])
        overlay.petView.onDragEnded?()
        XCTAssertEqual(ended, 1)
        var clicked = 0
        overlay.onClick = { clicked += 1 }
        overlay.petView.onClick?()
        XCTAssertEqual(clicked, 1, "Pet clicks are forwarded to the app model")
        overlay.updateMouseInteractivity(mouseLocation: CGPoint(x: -500, y: -500))
        XCTAssertTrue(overlay.petPanel.ignoresMouseEvents, "Click-through resumes after the drag ends")
        overlay.updateMouseInteractivity(mouseLocation: opaqueScreen)
        XCTAssertFalse(overlay.petPanel.ignoresMouseEvents)
    }
}
