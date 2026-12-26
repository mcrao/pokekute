# Pokekute — Design (v1)

> Design proposal from the Qwen4 Max ideation pass. It is kept as the architectural rationale; `docs/SPEC.md` is the final acceptance contract where scope differs (for example, Pikachu ships as original 48×48 procedural pixel art and v1 uses the permission-free polling probe only).

A cute pixel-art Pokémon companion for macOS. Pikachu lives beside the MacBook notch (or in a screen corner), reacts to your typing and clicks, idles, emotes, travels, and sleeps — a Pokémon-themed, meaningfully enhanced take on wayland-bongocat. Swift/AppKit, SPM, command-line build, macOS 14+, arm64, zero third-party runtime dependencies.

Vocabulary per codebase-design: **module** (interface + implementation), **interface** (everything a caller must know), **seam** (where an interface lives), **adapter** (a concrete thing filling a seam), **depth** (leverage at the interface), **locality** (change concentrates in one place).

## 1. Product scope

**v1 (one session, shippable):**
- One bundled character: Pikachu, ~24×24 px palette-indexed pixel art, nearest-neighbor scaled 2–4×.
- Behaviors: idle (blink, ear twitch, tail wag), typing taps (paws/spark cheeks), frenzy at high key rate, click startle, occasional wink, emotes (heart/sparkle) from the menu, sleep after inactivity + wake, travel walks along the menu-bar strip with notch peek-a-boo.
- Placement: notch-adjacent on notched displays, menu-bar strip or corner elsewhere; main display only; click-through by default, drag when "Interact" is toggled.
- Menu bar item: show/hide, Interact toggle, emote submenu, placement preference, size, sleep timeout, launch-at-login, permission status, quit.
- Input: CGEventTap when Input Monitoring is granted; **permission-free fallback** via `CGEventSource.secondsSinceLastEventType(.hidSystemState, …)` polling (activity intensity + idle time, no per-key detail). App is fully alive without any permission.
- Character format + loader shipped in v1 (Pikachu is its first customer); loading from `~/Library/Application Support/Pokekute/Characters/` works, but no editor/marketplace.

**v2+:** custom character authoring docs + validation CLI, hot reload, multiple companions, per-display placement, palette themes (recolor via palette swap — cheap because art is palette-indexed), scheduled sleep, focus-follow across displays, more Pokémon.

**Non-goals (deliberate):** no sprite physics/gameplay, no networking/telemetry, no key logging (counts and timestamps only, never key codes stored), no private APIs, no notarized installer in v1 (a `.app` bundle built by script is enough), no SpriteKit/Metal, no full Xcode project.

## 2. Key decisions — design it twice

### Decision A: overall architecture

**Alt 1 — Monolithic AppKit app.** An `NSPanel` subclass owns timers, event taps, animation state, and drawing. Fast to start, but the interface is "the whole app": no seam, nothing testable without a running window server, and every behavior change edits the same file. Zero locality. Rejected.

**Alt 2 — SpriteKit/ECS scene graph.** Nodes, actions, an entity system. Flexible for a game, but shallow for this product: the interface (scene, nodes, actions, physics, coordinate flips) is nearly as complex as what we need, pixel-perfect nearest-neighbor rendering fights the framework, and determinism requires fighting its clock. Over-engineered. Rejected.

**Alt 3 (chosen) — Pure core, thin adapters.** All behavior lives in three AppKit-free modules (`CharacterKit`, `CompanionBrain`, `ScenePlanner`) with value-type interfaces. AppKit/OS-touching code is confined to small adapters (overlay window, input source, clock/timer, settings store) plus a thin `AppShell` that wires them. **Leverage:** the entire companion is exercisable from `advance(to:activity:)` in a unit test. **Locality:** behavior bugs live in the brain; window bugs live in the overlay adapter; they cannot contaminate each other. **Seam placement:** at the OS edge, where things actually vary (production adapter + test fake = two adapters, a real seam). Dependency categories: brain/planner/character logic are *in-process* (no adapters needed); input, clock, persistence are *local-substitutable/external* and get injected ports.

### Decision B: animation interface — push vs pull

**Alt 1 — push:** brain subscribes to event callbacks (`onKeyDown`, `onTimer`, `onIdleTimeout`) and emits frame callbacks. Mirrors bongocat, but ordering of callbacks becomes part of the interface, tests must simulate interleavings, and every new behavior adds an entry point. Shallow and race-prone.

**Alt 2 (chosen) — pull, time-injected:** one entry point, `mutating func advance(to now: TimeInterval, activity: ActivitySnapshot) -> RenderState`. The shell calls it on a 12 fps timer; tests call it with scripted times. All scheduling (blink cadence, sleep timeout, travel timing) is computed from `now` deltas inside the implementation; randomness comes from an injected seeded RNG. Deterministic, minimal interface, maximal depth. The deletion test passes loudly: delete the brain and its complexity reappears in the window controller.

### Decision C: rendering — asset PNGs vs code-drawn vs palette grids

Chosen: **palette-indexed ASCII grids in JSON**, rendered once per frame to `CGImage`, drawn with `interpolationQuality = .none`. Alternatives: PNG sprite sheets (needs an art pipeline we don't have in-session; opaque to hand-editing) and pure code-drawn shapes (not data-driven, kills v2 custom characters). Grids are hand-authorable, diffable, trivially validatable, and make v2 palette themes a one-line palette swap. Trade-off: verbose JSON for large art — acceptable at 24×24, and the format also accepts a `sheet.png` + frame-rect variant later without changing the loader's interface.

## 3. Module map

```
AppShell (menu bar, settings UI, wiring, 12fps timer)
 ├─ CompanionBrain   [pure]  advance(to:activity:) -> RenderState
 │    └─ uses Character (from CharacterKit)
 ├─ ScenePlanner     [pure]  plan(screens:preference:size:) -> Placement
 ├─ CharacterKit     [pure]  CharacterLibrary.loadAll(...) -> [Character]
 ├─ OverlayAdapter   [AppKit seam: OverlayPresenting]
 ├─ ActivityAdapter  [seam: ActivitySource]  EventTap | Polling | Scripted(test)
 └─ SettingsStore    [seam: KeyValueStore]   UserDefaults | InMemory(test)
```

**CharacterKit** — interface: `CharacterLibrary.characters(from: [URL]) -> (loaded: [Character], errors: [LoadError])`; `Character` exposes `name`, `pixelSize`, `animations: [String: Animation]` (frames + per-frame duration + loop flag), and `image(forFrame:) -> CGImage` (cached). Hides: JSON parsing, strict validation (grid dimensions, palette refs, required animation names), palette→RGBA rendering, image caching. Bad custom characters produce errors, never crashes; Pikachu always loads from the bundle. Two real adapters justify the library seam: bundle source and user-directory source.

**CompanionBrain** — interface: `init(character: Character, config: BehaviorConfig, rng: inout SeededRNG)` and `advance(to:activity:) -> RenderState` where `RenderState = (frameID: String, walkProgress: Double?, facing: Direction)`. `ActivitySnapshot = (keyPresses: Int, mouseClicks: Int, secondsSinceLastInput: Double?)` — cumulative counts since last call, deltas computed internally. Hides: the full state machine (§5), rate windows, blink/emote scheduling, sleep/wake, travel decisions. No timers, no AppKit, no global clock — `now` is the only time source. This is the deepest module: two entry points, all behavior.

**ScenePlanner** — interface: `plan(screens: [ScreenInfo], preference: PlacementPreference, size: CGSize, walkProgress: Double?) -> Placement`. `ScreenInfo` is a value type (frame, menuBarHeight, notch: `NotchInfo?` with left/right auxiliary widths) mapped from `NSScreen` by the shell — the planner never touches AppKit. Hides: notch vs corner vs strip fallback logic, clamping so the sprite never overlaps the physical notch or screen edges, mapping `walkProgress` (0…1 along the walkable strip) to points, y-flip. Re-run on `didChangeScreenParametersNotification` and preference changes.

**OverlayAdapter** — seam `OverlayPresenting`: `present(_ frame: CGImage, at rect: CGRect, facing: Direction)`, `setInteractive(Bool)`, `onDrag: ((CGPoint) -> Void)?`. Implementation: borderless `NSPanel`, `level = .statusBar`, `collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]`, `isOpaque = false`, clear background, `ignoresMouseEvents = !interactive`, non-activating. Hides all window-server quirks. Thin by design — no behavior lives here.

**ActivityAdapter** — seam `ActivitySource`: `start()`, `stop()`, `snapshot(at: TimeInterval) -> ActivitySnapshot`, `permissionState: PermissionState`. Adapters: (1) `EventTapSource` — listen-only `CGEventTap` counting keyDown/leftMouseDown; if tap creation fails or gets disabled by the system, it degrades internally to (2) `PollingSource` — `CGEventSource.secondsSinceLastEventType` for keyboard/mouse, no permission needed, synthesizes approximate press counts from idle-time transitions; (3) `ScriptedSource` for tests/demo mode. The brain cannot tell which adapter is running — graceful degradation is a property of the seam, not scattered `if permission` checks. Privacy: counts only; key codes are never stored or logged.

**AppShell** — `NSStatusItem` menu, small settings window (AppKit, few controls), `SMAppService.mainApp` login-item toggle, owns the 12 fps `Timer` that does: snapshot → `brain.advance` → `planner.plan` → `overlay.present`. Deliberately shallow glue; if logic creeps in here, it belongs in the brain or planner.

**SettingsStore** — seam `KeyValueStore` (get/set `Codable` values). Adapters: `UserDefaults` (production), `InMemory` (tests). Hides nothing clever; exists so settings round-trips are testable and defaults live in one place (`Settings` struct: placement, scale, sleepTimeout, interact, launchAtLogin).

## 4. Character format (v1)

A character is a directory `Name.pokechar/` containing `character.json`:

```json
{
  "formatVersion": 1,
  "name": "Pikachu",
  "grid": { "width": 24, "height": 24 },
  "palette": { ".": null, "y": "#F8D030", "k": "#202020", "r": "#E05848", "b": "#785020", "w": "#FFFFFF" },
  "frames": {
    "idle-0": ["........kk....kk........", "...24 rows of 24 chars..."],
    "idle-blink": ["..."], "ear-twitch": ["..."], "tail-wag": ["..."],
    "tap-left": ["..."], "tap-right": ["..."], "frenzy-0": ["..."], "frenzy-1": ["..."],
    "startle": ["..."], "wink": ["..."], "sleep-0": ["..."], "sleep-1": ["..."],
    "wake": ["..."], "walk-0": ["..."], "walk-1": ["..."], "peek": ["..."],
    "emote-heart": ["..."], "emote-sparkle": ["..."]
  },
  "animations": {
    "idle":   { "frames": ["idle-0"], "fps": 1, "loop": true },
    "sleep":  { "frames": ["sleep-0", "sleep-1"], "fps": 1, "loop": true },
    "walk":   { "frames": ["walk-0", "walk-1"], "fps": 6, "loop": true },
    "frenzy": { "frames": ["frenzy-0", "frenzy-1"], "fps": 12, "loop": true },
    "tap-left": { "frames": ["tap-left", "idle-0"], "fps": 10, "loop": false }
  }
}
```

Rules the loader enforces: `.` (or any palette entry mapped to `null`) is transparent; every grid row matches `grid.width`, every frame has `grid.height` rows; chars must exist in the palette; required animations for v1: `idle`, `sleep`, `walk`, `frenzy`, `tap-left`, `tap-right`; one-shot frames referenced by the brain (`wink`, `startle`, `wake`, `peek`, emotes) fall back to `idle` if absent — so minimal custom characters need only ~6 frames. ~18 frames for Pikachu is a realistic in-session art budget. v2 keeps `formatVersion` and adds optional `sheet.png` frames and palette-theme overrides without interface changes.

## 5. Animation state machine (inside CompanionBrain)

States: `idle`, `tapping`, `frenzy`, `startled`, `emoting`, `sleeping`, `waking`, `traveling`.

| From | Trigger | To | Notes |
|---|---|---|---|
| idle | key delta > 0 | tapping | alternate tap-left/right per press, min 100 ms per tap |
| idle | mouse delta > 0 | startled | one-shot, 400 ms |
| tapping | ≥ 8 presses in rolling 1 s | frenzy | fast drum + sweat/spark frames |
| frenzy | rate < 4/s for 1 s | idle | hysteresis prevents flicker |
| idle | rng schedule (mean ~15 s) | idle | inject blink / ear-twitch / tail-wag / rare wink one-shots |
| idle | rng schedule (mean ~90 s, only if strip placement) | traveling | walkProgress 0→1 over ~8 s; at notch: `peek` frame, vanish, re-emerge other side |
| any awake | secondsSinceLastInput > sleepTimeout (default 120 s) | sleeping | loop sleep frames + Zzz |
| sleeping | any input delta | waking | one-shot, then idle |
| any | menu emote command (`queueEmote(_:)`, third entry point) | emoting | one-shot heart/sparkle, then return |

All thresholds live in `BehaviorConfig` with defaults; all timing derives from the injected `now`; all randomness from the seeded RNG. **Testing is deterministic:** a test constructs the brain with seed 42, feeds a scripted `[time, ActivitySnapshot]` timeline, and asserts the emitted `RenderState` sequence — e.g. burst of 10 presses in 0.5 s ⇒ frenzy frames; 130 s of zero deltas ⇒ sleep; a press ⇒ wake then idle. Polling adapter's coarse counts degrade frenzy accuracy but never correctness of idle/sleep/wake.

## 6. Notch / multi-display placement (no private APIs)

- **Notch detection:** `NSScreen.safeAreaInsets.top > 0` (macOS 12+) ⇒ notched. `auxiliaryTopLeftArea` / `auxiliaryTopRightArea` give the public rects flanking the notch. The notch is a physical cutout — nothing can draw on it — so "living on the island" means: sit in the menu-bar strip flush against one notch edge; travel walks the strip, plays `peek` (half-body) at the notch edge, hides for ~1 s, re-emerges on the other edge. This reads as peeking around the island and is fully public API.
- **Non-notched / external displays:** same walkable strip = menu-bar area (`frame.height - visibleFrame.height` accounting), or a corner (bottom-right default) if `preference == .corner`. Strip height ≈ 24–32 pt; a 24 px sprite at 2× fits menu-bar-adjacent without covering menu titles — prefer the **left auxiliary area** (app menus left, status items right; left-of-notch near the Apple menu edge has the least collision; planner clamps away from the leftmost 60 pt).
- **Fullscreen:** `.fullScreenAuxiliary` + `.canJoinAllSpaces` keeps the panel visible over fullscreen apps; setting "Hide in fullscreen" (v1 default off) simply hides the panel when the active app is fullscreen (detect via `NSWorkspace` frontmost app + `CGWindowListCopyWindowInfo` bounds check — public, cheap, once per second).
- **Multi-display v1:** main display only (`NSScreen.main`), re-plan on screen-parameter changes; per-display is v2. The planner already takes `[ScreenInfo]`, so v2 is a shell change, not a planner rewrite.
- **Click-through / drag:** `ignoresMouseEvents = true` always, except when the menu's "Interact" toggle is on; then the panel accepts drags (report deltas through `onDrag`, shell converts to a planner offset override) and a click triggers `startled`. Never steals focus (`NSPanel.StyleMask.nonactivatingPanel`), never becomes key.

## 7. Testing strategy and risks

**Unit tests (through interfaces, no AppKit):**
- CharacterKit: valid Pikachu loads; malformed grids/palette/missing animations produce specific `LoadError`s; unknown chars rejected; minimal 6-frame character loads with fallbacks; `image(forFrame:)` pixel spot-checks (corner transparent, known palette pixel).
- CompanionBrain: scripted timelines for every transition in §5; determinism (same seed ⇒ same sequence); frenzy hysteresis; sleep/wake; travel progress monotonic; emote queue.
- ScenePlanner: notched screen ⇒ placement inside auxiliary area, never overlapping notch rect; non-notched ⇒ strip/corner; tiny external display ⇒ clamped; walkProgress endpoints; y-flip correctness.
- SettingsStore: round-trip + defaults via InMemory adapter.

**Smoke tests (manual checklist, run once at the end):** overlay above normal windows and in fullscreen Spaces; click-through verified by clicking a link "through" Pikachu; Interact-drag; deny Input Monitoring ⇒ polling fallback still animates and sleeps; grant ⇒ per-key taps; unplug/replug external display; menu-bar collision eyeball; login-item toggle; memory/CPU sanity (12 fps of cached CGImages should be ~0% CPU).

**Top risks / mitigations:** (1) Event-tap permission friction → polling fallback is the default experience, permission is an upgrade, never a gate; tap can be silently disabled by macOS → detect `tapDisabledByTimeout` and re-enable or degrade. (2) Notch geometry varies by model → planner is pure and unit-tested against several synthetic `ScreenInfo`s; runtime always clamps. (3) Menu-bar overlap with status items → left-side default + corner preference escape hatch. (4) Blurry pixels → `.none` interpolation, integer scale factors only. (5) Art time blowout → 24×24 grid, ~18 frames, fallback rules mean even 8 frames ship a working character. (6) Timer energy impact → 12 fps, pause ticking entirely while `sleeping` except a 1 fps sleep loop.

## 8. Build order

1. SPM scaffold: `Pokekute` executable target + `PokekuteCore` library target (pure modules) + `PokekuteCoreTests`. `swift build && swift test` green from the start.
2. CharacterKit: format types, loader, validation, CGImage renderer + tests. Author Pikachu JSON (start with 8 core frames, add personality frames last).
3. CompanionBrain: state machine + SeededRNG + tests (scripted timelines).
4. ScenePlanner + tests (synthetic notched/non-notched screens).
5. OverlayAdapter + minimal AppShell: static Pikachu frame beside the notch; verify level, transparency, click-through, fullscreen.
6. Wire the 12 fps loop: timer → brain → planner → overlay. Add demo mode (`--demo` feeds ScriptedSource) so behavior is visible without permissions.
7. ActivityAdapter: PollingSource first (works immediately), then EventTapSource + permission status in menu.
8. Menu bar + settings + SettingsStore + SMAppService login item; drag/Interact; hide-in-fullscreen option.
9. Package `Pokekute.app` via `scripts/make-app.sh` (Info.plist with `LSUIElement=true`; Input Monitoring needs no usage string, so explain the permission in-app before requesting it), run the smoke checklist, polish frames.

Steps 2–4 are pure and fully tested before any window exists — the risky AppKit surface stays small and late, where it can't block progress.