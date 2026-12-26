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
| Built-in art | `PikachuArt`, `PixelCanvas`, `Character` | Generates Pikachu's 48×48 frames procedurally as original pixel art, including the four-frame side-view run cycle used by `walk`. |
| Custom characters | `CharacterJSONLoader`, `CharacterLibrary`, `CharacterLoadIssue`, `CharacterImportError`, `CharacterError` | Strictly validates `character.json`; lists built-in plus every valid bundle and reports invalid ones without throwing. |
| Image import | `ImageCharacterImporter`, `CharacterImageImportError` | Converts straight RGBA pixels into a valid 48×48 `.pokechar` JSON document: strips transparency or a plain border background, fits and quantizes the sprite, adds a two-frame idle bob, and derives safe unique ids/names. Sources are capped at 2048 px per side. Deterministic and AppKit-free. |
| Behaviour | `PetBrain`, `PetActivity`, `PetCommand`, `PetRenderState`, `BehaviorConfig`, `ReactionSensitivity` | Idle flourishes, typing window, rolling-window frenzy with hysteresis, click cheer, natural naps that activity can wake, forced manual naps that ignore activity until an explicit command or reminder cheer, menu commands. |
| Activity | `ActivityProbing`, `ActivityDetector`, `ActivitySample`, `ActivityDelta` | Turns event *ages* into key/click counts; tolerates unavailable probe values. |
| Placement | `ScreenInfo`, `DisplaySelector`, `ScenePlanner`, `Placement`, `TravelPlan`, `Perch`, `PetSize` | Notch/simulated-island geometry, corner margins, display choice, perimeter travel paths with easing, right/left and quarter-turn travel orientation, and 48/72/96 pt pet sizes. |
| Lifecycle | `RoamScheduler`, `NapTimeout`, `RoamInterval`, `BreakTimer`, `BreakReminderInterval`, `BreakReminderStatus` | Roam timing that never fires while asleep or already travelling; bounded setting enums; a deterministic break-reminder countdown that reports its status and fires once at the deadline. |
| Settings | `PokekuteSettings`, `SettingsStore`, `KeyValueStore`, `UserDefaultsKeyValueStore`, `InMemoryKeyValueStore` | Per-field lossy decoding to safe defaults; persistence behind a tiny protocol seam. |
| Rendering | `PixelRenderer`, `PixelColor`, `SpriteOrientation` | Premultiplied RGBA output, mirroring and quarter-turn rotation for direction-aware travel, nearest-neighbour scaling, PNG encoding. |

## App shell

`AppDelegate` builds the object graph and starts `AppModel`, which coordinates everything on the main actor:

- `SettingsStore(UserDefaultsKeyValueStore(.standard))` persists settings under `pokekute.settings.v1`.
- `CharacterLibrary(customDirectory: …/Application Support/Pokekute/Characters)` loads Pikachu and custom bundles.
- `SystemActivityProbe` implements `ActivityProbing` with `CGEventSource.secondsSinceLastEventType` for key-down and mouse-button-down events. Only "seconds ago" values are read; no key codes, characters, or pointer coordinates are accessed, so no permission prompt or Input Monitoring is required.
- `LoginItemController` wraps `SMAppService.mainApp`; failures surface as `LoginItemError` and revert the persisted preference.
- `PikachuSoundPlayer` implements `SoundPlaying` with `NSSound` over two bundled clips: `pikachu.wav` for break reminders and `pika.wav` for pet clicks. `PikachuSoundAssets` finds them in `Contents/Resources` (packaged app) or SwiftPM's resource bundle (`swift run`/tests); separate sound slots let the clips overlap. `AppModel` owns the `BreakTimer`, publishes `BreakReminderStatus` for the Settings countdown, restarts/stops it from the menu, on expiry queues a `cheer` with `PetBrain` and calls the reminder sound once, and forwards pet clicks to the click sound.
- `OverlayController` owns two borderless, non-activating `NSPanel`s at `.statusBar` level: the pet window and a pill window one level higher for the simulated island on non-notched displays. The pill sits above the pet so the pet can run behind it. The pet panel stays click-through except when the cursor is over an opaque pet pixel (sampled on each 30 Hz update), where `PetView` accepts a drag. `PetView` caches a per-frame alpha mask, overrides `hitTest` to claim only opaque pixels, accepts first mouse so the panel never activates, and reports screen-space drag offsets through `OverlayController` to `AppModel`.
- `StatusBarController` owns the menu-bar item (a template Pikachu-face icon) and rebuilds its menu from model state whenever it opens, including the Break Reminder submenu (countdown/finished notice, duration choices, stop/dismiss, Test Pikachu Sound, which plays `pikachu.wav`).
- `SettingsWindowController` hosts the SwiftUI `SettingsView`; every control writes through `AppModel.updateSettings`, so changes apply immediately and persist. Settings and the Character submenu expose Add Character from Image…, How to Add Characters…, Reveal Characters Folder…, and Reload Characters. The Break Reminder section edits the saved duration, starts/stops the countdown, shows live status, and previews Pikachu's sound.
- `PetView` turns a mouse-down/up with movement within 4 pt into an `onClick` callback (a drag beyond that slop plays no click sound); `OverlayController` forwards it to `AppModel.playPetClickSound()`. `scripts/build-app.sh` copies `pikachu.wav` and `pika.wav` from SwiftPM's resource bundle into `Pokekute.app/Contents/Resources`.
- `CharacterImageLoader` is the AppKit/ImageIO adapter: it decodes and orientation-corrects a chosen image into a straight RGBA buffer, then `AppModel.importCharacter(fromImageAt:)` calls `ImageCharacterImporter`, writes a unique `<id>.pokechar/character.json`, reloads the library, and selects the new character. `AppModel` keeps the dragged free position in memory only; it clamps to the display under the pet, updates the active display when dragged across screens, hides the simulated pill at a free position, and turns the next perch change or roam into travel that starts from the free origin. Size, display, and screen-geometry changes clear the free position and snap.

### Tick loop

A 30 Hz `Timer` drives `AppModel.tick(at:)`:

1. Sample the probe and convert key/click ages into counts with `ActivityDetector` (or skip and reset when reactions are disabled).
2. Advance `BreakTimer` and refresh the published status; when the deadline is reached, queue a `cheer` and play the bundled `pikachu.wav` sound once.
3. Advance `PetBrain` to get the current clip and frame.
4. Ask `RoamScheduler` whether it is time to move to the next perch; if so, start travel.
5. Advance an in-flight travel plan (`TravelPlan.origin(at:)`) along the screen perimeter, showing the `walk` run cycle. `TravelPlan.orientation(at:)` mirrors it when running left and turns it a quarter turn on vertical stretches: down the right edge is the right-facing sprite rotated clockwise, down the left edge is the left-facing sprite rotated counterclockwise, with matching turns when climbing.
6. Render the frame through `PixelRenderer` (cached per character, frame, and orientation) and hand geometry/image to `OverlayController`, showing the simulated pill only when on an island perch or travelling and not when the pet sits at a free dragged position. `OverlayController` refreshes click-through state from the current cursor location and alpha mask.

`NSApplication.didChangeScreenParametersNotification` triggers `handleScreensChanged()`, which re-resolves the display, falls back to automatic selection when the chosen display disconnects, and re-plans placement. `NSWorkspace.didWakeNotification` resets activity detection and refreshes geometry.

## Testing

`Tests/PokekuteCoreTests` (171 tests, 11 suites) covers character and loader validation, pixel rendering, mirroring and quarter-turn orientations, the run cycle, activity detection, brain transitions and determinism (including forced naps ignoring activity until toggled awake), placement/travel geometry and facing, display selection, settings decoding (including break-reminder duration clamping), the break-reminder timer (deadline, single fire, restart/stop, countdown text), the character library, image-to-character conversion (background removal, scaling, palette quantization, id/name derivation, deterministic output, graceful fallbacks), and the shipped Ember example.

`Tests/PokekuteAppTests` (43 tests, 3 suites) covers the app shell: `AppModel` driven with fake `ActivityProbing`, `LoginItemControlling`, `SoundPlaying`, and in-memory settings stores (startup fallback, live settings apply and persistence, break-reminder start/countdown/sound/cheer/reset, reminder waking a manual nap, forced nap staying asleep through menu-click activity until Wake Up, bundled `pikachu.wav` and `pika.wav` validity, click sound wiring, travel (including downward-facing sprites on vertical stretches) and size changes, free dragging that cancels travel and clamps across displays, roaming suppression and restart after a drag, next-perch travel from a dropped spot, simulated-pill visibility, size/screen resets, display disconnect fallback, reactions-off nap timer, character switching, image import writing non-overwriting bundles, preserving orientation, and rejecting bad input, launch-at-login revert paths, hidden/roaming behaviour), `OverlayController` panel flags and geometry, opaque-pixel hit testing, click-through toggling, drag forwarding, and the mouse-up click callback, and the status-menu structure and actions, including Break Reminder start, countdown, stop, and Test Pikachu Sound (playing `pikachu.wav`). Because the login-item seam has a real test fake, the app can test failure paths without touching `SMAppService`.

Tests are written in XCTest style with `import Testing` and a small local `XCTestShim` of `XCTAssert*` helpers (one copy per test target). Apple Command Line Tools ship the Swift Testing framework but not the XCTest module, and SwiftPM does not add the CLT framework search paths for test targets on CLT-only installs. `make test` supplies those search paths when needed; full Xcode installs run plain `swift test`.

## Export modes

`Pokekute` is both the app and a small CLI:

- `--export-preview <png>` renders the contact sheet in `docs/preview.png`.
- `--export-character-preview <bundle-or-json> <png>` renders the same sheet for a custom character, such as `docs/ember-preview.png`.
- `--export-iconset <dir>` writes an `AppIcon.iconset` folder from the same Pikachu art the app displays; `scripts/build-app.sh` converts it to `.icns` with `iconutil`.
- `--version` and `--help` print metadata and usage.
