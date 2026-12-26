# Architecture

Pokekute is split into a pure Swift core and a thin AppKit/SwiftUI app shell.

```
Sources/
├── PokekuteCore/   pure behaviour, geometry, character format, rendering, activity parsing
└── Pokekute/       AppKit/SwiftUI/SMAppService adapters, CLI export modes, wiring
```

`PokekuteCore` imports only Foundation, CoreGraphics, ImageIO, and UniformTypeIdentifiers. It never imports AppKit, SwiftUI, or ServiceManagement, never reads the clock, and never uses system randomness. Time arrives through `now: TimeInterval` parameters and random choices come from an injected `SeededRNG`, which is what lets the brain, roaming, and travel be tested without a UI or real timers.

## Core pieces

| Area | Types | Responsibility |
| --- | --- | --- |
| Character model | `Character`, `SpriteFrame`, `PixelPalette`, `AnimationClip`, `ResolvedClip`, `ClipKind` | Validated palette-indexed art and clips; resolves missing clips through fallback chains and samples frames at any elapsed time. |
| Built-in art | `PikachuArt`, `PixelCanvas`, `Character` | Generates Pikachu's 48×48 frames procedurally as original pixel art. |
| Custom characters | `CharacterJSONLoader`, `CharacterLibrary`, `CharacterLoadIssue`, `CharacterImportError`, `CharacterError` | Strictly validates `character.json`; lists built-in plus every valid bundle and reports invalid ones without throwing. |
| Behaviour | `PetBrain`, `PetActivity`, `PetCommand`, `PetRenderState`, `BehaviorConfig`, `ReactionSensitivity` | Idle flourishes, typing window, rolling-window frenzy with hysteresis, click cheer, natural and forced naps, menu commands. |
| Activity | `ActivityProbing`, `ActivityDetector`, `ActivitySample`, `ActivityDelta` | Turns event *ages* into key/click counts; tolerates unavailable probe values. |
| Placement | `ScreenInfo`, `DisplaySelector`, `ScenePlanner`, `Placement`, `TravelPlan`, `Perch`, `PetSize` | Notch/simulated-island geometry, corner margins, display choice, perimeter travel paths with easing. |
| Lifecycle | `RoamScheduler`, `NapTimeout`, `RoamInterval` | Roam timing that never fires while asleep or already travelling; bounded setting enums. |
| Settings | `PokekuteSettings`, `SettingsStore`, `KeyValueStore`, `UserDefaultsKeyValueStore`, `InMemoryKeyValueStore` | Per-field lossy decoding to safe defaults; persistence behind a tiny protocol seam. |
| Rendering | `PixelRenderer`, `PixelColor` | Premultiplied RGBA output, nearest-neighbour scaling, PNG encoding. |

## App shell

`AppDelegate` builds the object graph and starts `AppModel`, which coordinates everything on the main actor:

- `SettingsStore(UserDefaultsKeyValueStore(.standard))` persists settings under `pokekute.settings.v1`.
- `CharacterLibrary(customDirectory: …/Application Support/Pokekute/Characters)` loads Pikachu and custom bundles.
- `SystemActivityProbe` implements `ActivityProbing` with `CGEventSource.secondsSinceLastEventType` for key-down and mouse-button-down events. Only "seconds ago" values are read; no key codes, characters, or pointer coordinates are accessed, so no permission prompt or Input Monitoring is required.
- `LoginItemController` wraps `SMAppService.mainApp`; failures surface as `LoginItemError` and revert the persisted preference.
- `OverlayController` owns two borderless, non-activating, click-through `NSPanel`s at `.statusBar` level: the pet window and a pill window one level higher for the simulated island on non-notched displays. The pill sits above the pet so the pet can walk behind it.
- `StatusBarController` owns the menu-bar item (a template Pikachu-face icon) and rebuilds its menu from model state whenever it opens.
- `SettingsWindowController` hosts the SwiftUI `SettingsView`; every control writes through `AppModel.updateSettings`, so changes apply immediately and persist.

### Tick loop

A 30 Hz `Timer` drives `AppModel.tick(at:)`:

1. Sample the probe and convert key/click ages into counts with `ActivityDetector` (or skip and reset when reactions are disabled).
2. Advance `PetBrain` to get the current clip and frame.
3. Ask `RoamScheduler` whether it is time to move to the next perch; if so, start travel.
4. Advance an in-flight travel plan (`TravelPlan.origin(at:)`) along the screen perimeter, showing the `walk` clip.
5. Render the frame through `PixelRenderer` (cached per character) and hand geometry/image to `OverlayController`, showing the simulated pill only when on an island perch or travelling.

`NSApplication.didChangeScreenParametersNotification` triggers `handleScreensChanged()`, which re-resolves the display, falls back to automatic selection when the chosen display disconnects, and re-plans placement. `NSWorkspace.didWakeNotification` resets activity detection and refreshes geometry.

## Testing

`Tests/PokekuteCoreTests` (150 tests) covers character and loader validation, pixel rendering, activity detection, brain transitions and determinism, placement/travel geometry, display selection, settings decoding, the character library, and the shipped Ember example.

`Tests/PokekuteAppTests` (23 tests) covers the app shell: `AppModel` driven with fake `ActivityProbing`, `LoginItemControlling`, and in-memory settings stores (startup fallback, live settings apply and persistence, travel and size changes, display disconnect fallback, reactions-off nap timer, character switching, launch-at-login revert paths, hidden/roaming behaviour), `OverlayController` panel flags and geometry, and the status-menu structure and actions. Because the login-item seam now has a real test fake, the app can test failure paths without touching `SMAppService`.

Tests are written in XCTest style with `import Testing` and a small local `XCTestShim` of `XCTAssert*` helpers (one copy per test target). Apple Command Line Tools ship the Swift Testing framework but not the XCTest module, and SwiftPM does not add the CLT framework search paths for test targets on CLT-only installs. `make test` supplies those search paths when needed; full Xcode installs run plain `swift test`.

## Export modes

`Pokekute` is both the app and a small CLI:

- `--export-preview <png>` renders the contact sheet in `docs/preview.png`.
- `--export-character-preview <bundle-or-json> <png>` renders the same sheet for a custom character, such as `docs/ember-preview.png`.
- `--export-iconset <dir>` writes an `AppIcon.iconset` folder from the same Pikachu art the app displays; `scripts/build-app.sh` converts it to `.icns` with `iconutil`.
- `--version` and `--help` print metadata and usage.
