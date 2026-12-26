# Pokekute — Acceptance Spec

This is the implementation contract for v1 plus the enhancement rounds (run-cycle travel, smaller default size, free mouse dragging, image-to-character import, vertical-edge turning, the break reminder with its bundled Pikachu sound, and the pet click sound). `docs/DESIGN.md` records the Qwen4 Max ideation pass and architectural rationale; where the two differ, this spec and the shipped code win.

## Product

Pokekute is a native macOS menu-bar companion: a pixel-art Pikachu that lives beside the MacBook notch/island or in a screen corner, reacts to typing and clicking, naps, emotes, strolls between perches, and reminds you to take a break after a focus stretch. It is inspired by wayland-bongocat, with a Pokémon theme and a data-driven character format for adding more characters.

## Requirements

### R1 — Character and animation
- R1.1 Ships with a built-in Pikachu drawn as original 48×48 palette-indexed pixel art.
- R1.2 Animated clips: idle (breathing/tail), blink, ear twitch, wink, tail wag, typing, frenzy, cheer, sleep, and walk. Built-in Pikachu uses `walk` as a four-frame side-profile run cycle (crouch, push-off, stretched airborne leap, landing) with full-body silhouette changes, ears swept back, and tail trailing. During travel the sprite mirrors to run left or right, and turns a quarter turn on vertical stretches so it runs down or up the screen edge it is on (clockwise on the right edge, counterclockwise on the left edge when descending, with matching upward turns).
- R1.3 Sprites render crisp with nearest-neighbour scaling; sizes are small (48 pt), medium (72 pt, default), and large (96 pt) for built-in and custom characters alike.
- R1.4 Every frame and clip is valid: the canvas is square (8–64 px per side), dimensions match, palette indices resolve, durations are positive, and a clip does not repeat a frame.

### R2 — Behaviour
- R2.1 Idle Pikachu blinks, twitches ears, wags its tail, and occasionally winks on a seeded random schedule.
- R2.2 Keyboard activity triggers the typing animation; rapid typing within a rolling one-second window triggers frenzy; it calms down with hysteresis.
- R2.3 Mouse clicks trigger a cheerful reaction.
- R2.4 Activity wakes Pikachu from a natural (inactivity) nap. A manual nap started with **Take a Nap** ignores keyboard, mouse, and observed-input activity — including the click that opens the menu-bar menu — and keeps showing the sleep clip until the user chooses **Wake Up** (explicit **Cheer!** / **Wink** commands also wake it) or a break reminder expires and wakes it automatically.
- R2.5 Pikachu falls asleep after a configurable inactivity period (default 3 minutes; can be disabled) and can be put to nap / woken from the menu. Activity keeps the nap timer fresh even when typing/click reactions are turned off. A manual nap never converts to or ends as a natural nap; waking restarts the inactivity timer.
- R2.6 Menu commands trigger cheer, wink, nap/wake, and moving to the next perch.
- R2.7 Optional roaming moves Pikachu to the next perch on an interval (default on, 90 seconds). Pikachu does not roam while asleep, already travelling, or being dragged; after a drag ends the roam countdown starts fresh.
- R2.8 Behaviour is deterministic under an injected clock and seeded RNG and is tested without AppKit; app-layer drag, reminder, and import coordination is tested with fake adapters.
- R2.9 Break reminder: the user can start a 15, 30, 45, or 60-minute countdown from the menu-bar **Break Reminder** submenu or Settings, with 30 minutes as the persisted default. Starting while another countdown is running restarts it with the chosen duration; the chosen duration is saved in settings. The running countdown is shown in Settings (`m:ss`) and in the menu submenu (`Next break in m:ss`), and can be stopped or dismissed. When time expires, Pikachu queues a cheer (waking if naturally or manually asleep) and plays the bundled `pikachu.wav` sound exactly once, and the reminder enters a finished state until dismissed or restarted. Resetting settings stops the reminder and restores the default duration. The countdown is in memory only, runs only while the app is open, and does not alter macOS Focus / Do Not Disturb.
- R2.10 Pet click sound: clicking the pet's opaque pixels with the mouse (mouse-down followed by mouse-up without moving more than 4 pt) plays the bundled `pika.wav` sound. Dragging the pet (moving beyond the click slop, even across a display) does not play the click sound; transparent pixels remain click-through and silent. The click sound is independent of the typing/click reaction setting and of the break-reminder sound.

### R3 — Placement and overlay
- R3.1 Perches: island leading (left of notch), island trailing (right of notch), bottom-leading corner, bottom-trailing corner.
- R3.2 On notched displays, geometry is derived from public `NSScreen` APIs (`safeAreaInsets`, `auxiliaryTopLeftArea`, `auxiliaryTopRightArea`); no private APIs. Pikachu tucks against the notch and travels behind it.
- R3.3 On displays without a notch, island perches show a simulated black pill at top centre; Pikachu passes behind it while travelling.
- R3.4 Corner perches stay inside `visibleFrame` with margins, avoiding Dock and menu bar.
- R3.5 The pet window is transparent, borderless, non-activating, joins all spaces, and stays out of full-screen Spaces by default. It is click-through except over the current frame's opaque pet pixels, where a mouse drag can begin (`acceptsFirstMouse` is true so the first click works without activating the app). An opt-in setting allows showing over full-screen apps.
- R3.6 Changing perch or moving to the next perch animates travel along the screen perimeter using the `walk` run cycle, mirrored on horizontal stretches and turned 90° on vertical stretches to face down or up the screen edge; display, size, or screen-layout changes snap cleanly to the new placement.
- R3.9 Dragging the pet cancels any travel in progress and pins it where it was caught. The dragged position is clamped to the screen under its centre (it may cross onto another display) and is kept in memory only; the simulated island pill is hidden while the pet is at a free position. The next manual or automatic move starts from the free position, clears it, and travels to the next perch. Changing size, display, or connected-screen geometry clears the free position and snaps to the planned perch. A click without movement leaves the pet on its perch.
- R3.7 A display can be chosen in settings (automatic prefers a built-in notched display, then main). Disconnecting a display falls back to automatic and re-plans.
- R3.8 Screen parameter changes re-plan placement without restarting.

### R4 — Input and privacy
- R4.1 Activity is detected without any permission prompt using public `CGEventSource` idle-time polling.
- R4.2 Activity detection never reads, stores, logs, or transmits key codes, interpreted characters, cursor position, window titles, or application names; it only compares timestamp ages for keyboard and mouse-button activity. Local pet interaction separately reads the pointer location transiently to decide whether the cursor is over opaque pet pixels and to compute drag offsets; those coordinates are never stored, logged, or transmitted, and require no permission.
- R4.3 If the probe reports unavailable values, the app degrades to idle-only behaviour without crashing. Reactions can be disabled in settings; the pet then stays in idle/sleep/roam behaviour and never shows typing, frenzy, or click reactions, while real activity still resets the nap timer.

### R5 — App experience
- R5.1 Menu-bar-only app (`LSUIElement`): no Dock icon.
- R5.2 Status menu: quick actions (cheer, wink, nap/wake, move), perch picker, character picker plus Add Character from Image…, How to Add Characters…, Reveal Characters Folder…, and Reload Characters, a Break Reminder submenu (start 15/30/45/60-minute timer, live countdown or finished notice, stop/dismiss, Test Pikachu Sound), show/hide, settings, launch at login, about, quit.
- R5.3 Settings window (SwiftUI) edits character, display, perch, size, reactions/sensitivity, nap timeout, idle flourishes, roam + interval, break reminder duration/start/stop/status/Test Sound, show over full-screen, and launch at login; changes apply immediately and persist across launches. The Character section includes Add Character from Image…, How to Add Characters…, Reveal Characters Folder…, and Reload Characters, and shows import/load errors.
- R5.4 Unknown or missing settings keys decode to safe defaults; out-of-range numeric values are clamped.
- R5.5 Launch at login uses `SMAppService.mainApp` and reports failure gracefully without corrupting saved preferences.
- R5.6 Two 44.1 kHz mono 16-bit PCM WAV clips — `pikachu.wav` (break reminder, ~1.05 s) and `pika.wav` (pet click, ~0.47 s) — are bundled from `Sources/Pokekute/Resources/`. `scripts/build-app.sh` copies them into `Contents/Resources/`; `swift run`, tests, and the packaged app resolve them through `PikachuSoundAssets` without network access. `PikachuSoundPlayer` plays each clip through the default output via `NSSound` in a separate slot so reminder and click sounds can overlap; if a clip is missing or unreadable the app stays silent without crashing. `SoundPlaying` is an injected seam so tests verify exactly when each sound plays.

### R6 — Custom characters
- R6.1 Characters are folders `Name.pokechar/character.json` in `~/Library/Application Support/Pokekute/Characters/`. The Characters folder is created on demand for imports and folder reveal.
- R6.2 The loader strictly validates format version, id, square grid dimensions (8–64 px per side), palette keys/colours, frame rows, references, and animation durations in a deterministic order; invalid characters produce actionable diagnostics and never crash or displace Pikachu. File size is bounded before decoding.
- R6.3 Only `idle` is required. Missing optional clips degrade through documented fallbacks, so a minimal character needs one animation.
- R6.4 A runnable example custom character and authoring guide ship in the repo (`Examples/Characters/ember.pokechar/`, `docs/CHARACTERS.md`).
- R6.5 The app lists valid custom characters in menu/settings and can reveal the characters folder.
- R6.6 **Add Character from Image…** reads PNG, JPEG, HEIC, TIFF, or GIF via ImageIO (orientation applied, source bounded to 2048 px per side), converts it in pure core Swift, and writes a new valid `.pokechar/character.json` without ever overwriting an existing bundle (unique id suffix `-2`, `-3`, …). Transparent pixels are respected; for fully opaque images a uniform border background is flood-filled away when it wraps the corners, otherwise the image is kept intact (a solid image is never erased). The sprite is trimmed, area-averaged down or nearest-neighbour up to fit a centred 44 px box in a 48×48 canvas, quantized deterministically to at most 31 opaque colours plus transparency, and given a two-frame idle bob. The new character is reloaded and selected; failures show a typed error, leave the active character and library unchanged, and leave no partial bundle behind.
- R6.7 **How to Add Characters…** opens a plain-language guide covering image import, dropping in `.pokechar` folders, and authoring/tweaking bundles, with a button to open the Characters folder.

### R7 — Build, install, documentation
- R7.1 `swift build` passes and the test suite runs from the command line with no third-party dependencies (`swift test` with full Xcode; `make test` supplies the framework search paths on Command Line Tools-only installs).
- R7.2 `make app` produces an ad-hoc-signed `dist/Pokekute.app` with an icon and correct `Info.plist`; `make install` installs to `/Applications` (fallback `~/Applications`); `make dist` produces zip and DMG artifacts.
- R7.3 README covers features, install, usage, privacy, custom characters, build/test, limitations, and credits.
- R7.4 Generated preview images exist in `docs/` (built-in Pikachu and the shipped Ember example) and are embedded in the README; both are reproducible from the CLI (`--export-preview`, `--export-character-preview`).

### Out of scope for v1
- Event taps / Input Monitoring, per-key tap-left/tap-right animation, music, a custom sound picker or additional audio clips, system Focus / Do Not Disturb automation, multiple simultaneous pets, a full character/frame editor or marketplace, automatic background removal from arbitrary photos, Developer ID notarization, Intel-specific verification.

## Verification
- Unit tests cover character/loader validation, pixel rendering, mirroring and quarter-turn orientations, run-cycle frames, activity detection, brain transitions and determinism, manual-nap persistence against activity, placement/travel geometry and facing, display resolution, settings, break-reminder countdown/interval logic, character library, and image-to-character conversion. App tests cover break-reminder persistence/sound/cheer/reset, reminder waking a manual nap, forced nap ignoring menu-click activity until Wake Up, bundled `pikachu.wav`/`pika.wav` validity and click-sound wiring, opaque-pixel hit testing, drag/clamping/free-position behaviour, the image-import bundle flow, and status-menu break-reminder actions.
- A CLI preview export renders all clips for visual inspection.
- `scripts/smoke-test.sh` (`make smoke`) verifies the built app starts, shows its overlay window, and quits cleanly.
