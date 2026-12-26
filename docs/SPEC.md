# Pokekute v1 — Acceptance Spec

This is the implementation contract for v1. `docs/DESIGN.md` records the Qwen4 Max ideation pass and architectural rationale; where the two differ, this spec and the shipped code win.

## Product

Pokekute is a native macOS menu-bar companion: a pixel-art Pikachu that lives beside the MacBook notch/island or in a screen corner, reacts to typing and clicking, naps, emotes, and strolls between perches. It is inspired by wayland-bongocat, with a Pokémon theme and a data-driven character format for adding more characters.

## Requirements

### R1 — Character and animation
- R1.1 Ships with a built-in Pikachu drawn as original 48×48 palette-indexed pixel art.
- R1.2 Animated clips: idle (breathing/tail), blink, ear twitch, wink, tail wag, typing, frenzy, cheer, sleep, walk.
- R1.3 Sprites render crisp with nearest-neighbour scaling; sizes are small (48 pt), medium (96 pt, default), and large (144 pt).
- R1.4 Every frame and clip is valid: the canvas is square (8–64 px per side), dimensions match, palette indices resolve, durations are positive, and a clip does not repeat a frame.

### R2 — Behaviour
- R2.1 Idle Pikachu blinks, twitches ears, wags its tail, and occasionally winks on a seeded random schedule.
- R2.2 Keyboard activity triggers the typing animation; rapid typing within a rolling one-second window triggers frenzy; it calms down with hysteresis.
- R2.3 Mouse clicks trigger a cheerful reaction.
- R2.4 Activity wakes Pikachu from sleep.
- R2.5 Pikachu falls asleep after a configurable inactivity period (default 3 minutes; can be disabled) and can be put to nap / woken from the menu. Activity keeps the nap timer fresh even when typing/click reactions are turned off.
- R2.6 Menu commands trigger cheer, wink, nap/wake, and moving to the next perch.
- R2.7 Optional roaming moves Pikachu to the next perch on an interval (default on, 90 seconds). Pikachu does not roam while asleep.
- R2.8 All behaviour is deterministic under an injected clock and seeded RNG and is tested without AppKit.

### R3 — Placement and overlay
- R3.1 Perches: island leading (left of notch), island trailing (right of notch), bottom-leading corner, bottom-trailing corner.
- R3.2 On notched displays, geometry is derived from public `NSScreen` APIs (`safeAreaInsets`, `auxiliaryTopLeftArea`, `auxiliaryTopRightArea`); no private APIs. Pikachu tucks against the notch and travels behind it.
- R3.3 On displays without a notch, island perches show a simulated black pill at top centre; Pikachu passes behind it while travelling.
- R3.4 Corner perches stay inside `visibleFrame` with margins, avoiding Dock and menu bar.
- R3.5 The pet window is transparent, borderless, non-activating, click-through, joins all spaces, and stays out of full-screen Spaces by default. An opt-in setting allows showing over full-screen apps.
- R3.6 Changing perch animates travel along the screen perimeter; display or size changes snap cleanly to the new placement.
- R3.7 A display can be chosen in settings (automatic prefers a built-in notched display, then main). Disconnecting a display falls back to automatic and re-plans.
- R3.8 Screen parameter changes re-plan placement without restarting.

### R4 — Input and privacy
- R4.1 Activity is detected without any permission prompt using public `CGEventSource` idle-time polling.
- R4.2 The app never reads, stores, logs, or transmits key codes, characters, or mouse coordinates; it only compares timestamps for keyboard and mouse-button activity.
- R4.3 If the probe reports unavailable values, the app degrades to idle-only behaviour without crashing. Reactions can be disabled in settings; the pet then stays in idle/sleep/roam behaviour and never shows typing, frenzy, or click reactions, while real activity still resets the nap timer.

### R5 — App experience
- R5.1 Menu-bar-only app (`LSUIElement`): no Dock icon.
- R5.2 Status menu: quick actions (cheer, wink, nap/wake, move), perch picker, character picker, show/hide, settings, launch at login, about, quit.
- R5.3 Settings window (SwiftUI) edits character, display, perch, size, reactions/sensitivity, nap timeout, idle flourishes, roam + interval, show over full-screen, and launch at login; changes apply immediately and persist across launches.
- R5.4 Unknown or missing settings keys decode to safe defaults; out-of-range numeric values are clamped.
- R5.5 Launch at login uses `SMAppService.mainApp` and reports failure gracefully without corrupting saved preferences.

### R6 — Custom characters
- R6.1 Characters are folders `Name.pokechar/character.json` in `~/Library/Application Support/Pokekute/Characters/`.
- R6.2 The loader strictly validates format version, id, square grid dimensions (8–64 px per side), palette keys/colours, frame rows, references, and animation durations in a deterministic order; invalid characters produce actionable diagnostics and never crash or displace Pikachu. File size is bounded before decoding.
- R6.3 Only `idle` is required. Missing optional clips degrade through documented fallbacks, so a minimal character needs one animation.
- R6.4 A runnable example custom character and authoring guide ship in the repo (`Examples/Characters/ember.pokechar/`, `docs/CHARACTERS.md`).
- R6.5 The app lists valid custom characters in menu/settings and can reveal the characters folder.

### R7 — Build, install, documentation
- R7.1 `swift build` passes and the test suite runs from the command line with no third-party dependencies (`swift test` with full Xcode; `make test` supplies the framework search paths on Command Line Tools-only installs).
- R7.2 `make app` produces an ad-hoc-signed `dist/Pokekute.app` with an icon and correct `Info.plist`; `make install` installs to `/Applications` (fallback `~/Applications`); `make dist` produces zip and DMG artifacts.
- R7.3 README covers features, install, usage, privacy, custom characters, build/test, limitations, and credits.
- R7.4 Generated preview images exist in `docs/` (built-in Pikachu and the shipped Ember example) and are embedded in the README; both are reproducible from the CLI (`--export-preview`, `--export-character-preview`).

### Out of scope for v1
- Event taps / Input Monitoring, per-key tap-left/tap-right animation, drag-to-move interaction, audio, multiple simultaneous pets, a character editor/marketplace, Developer ID notarization, Intel-specific verification.

## Verification
- Unit tests cover character/loader validation, pixel rendering, activity detection, brain transitions and determinism, placement/travel geometry, display resolution, settings, and character library.
- A CLI preview export renders all clips for visual inspection.
- `scripts/smoke-test.sh` (`make smoke`) verifies the built app starts, shows its overlay window, and quits cleanly.
