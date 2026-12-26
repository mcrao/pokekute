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
}
