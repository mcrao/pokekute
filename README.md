# Pokekute

A tiny pixel-art Pikachu that lives beside your MacBook's notch and reacts to your typing.

Pokekute is a native macOS menu-bar companion inspired by [wayland-bongocat](https://github.com/saatvik333/wayland-bongocat) and desktop Bongo Cat pets. It is a single self-contained app: no Dock icon, no third-party runtime dependencies, no Input Monitoring prompt, and no network access. Pikachu is bundled; add your own characters from an image or with a JSON `.pokechar` bundle, and set a focus timer so Pikachu reminds you to take a break.

![Pokekute preview: every Pikachu clip and frame](docs/preview.png)

## Features

- **Animated Pikachu** — original 48×48 palette-indexed pixel art with idle breathing, blinking, ear twitches, winks, tail wags, cheer, typing, frenzy, sleep, and a four-frame side-view run cycle (crouch, push-off, airborne leap, landing), all rendered with crisp nearest-neighbour scaling.
- **Typing and clicking reactions** — key presses switch to the typing animation; sustained rapid typing (configurable: 5, 8, or 12 presses per second) triggers a frenzy with hysteresis; mouse clicks get a cheerful hop. Activity wakes Pikachu from a natural nap; a manual **Take a Nap** stays asleep through typing and mouse clicks (including opening the menu bar) until you choose **Wake Up**, or a break reminder expires.
- **Idle life** — a seeded random schedule keeps Pikachu blinking, twitching, wagging, and winking while you are away. It falls asleep after 3 minutes of inactivity by default (configurable or disabled).
- **Notch-aware placement** — sits on either side of the MacBook notch using public `NSScreen` safe-area APIs, or in the bottom-left / bottom-right corner of the visible screen area. On displays without a notch, island perches show a simulated black pill that Pikachu can walk behind.
- **Perch travel and roaming** — changing perch sends Pikachu running along the screen perimeter with a full-body side-profile run cycle: it crouches, pushes off, stretches out airborne with ears swept back and tail trailing, then lands on each stride. It mirrors when running left or right and turns a quarter turn on vertical stretches — clockwise down the right edge, counterclockwise down the left edge, with matching upward turns — so it always faces where it is going instead of sliding sideways. Optional roaming moves to the next perch every 90 seconds by default (never while asleep or being dragged).
- **Drag it anywhere** — grab Pikachu on its opaque pixels and drag it freely, even across displays. The next manual or automatic move runs from where you dropped it to the next perch; changing size, display, or screen layout snaps it back to a perch.
- **Break reminder with Pikachu's sound** — choose a 15, 30, 45, or 60-minute focus timer from the menu-bar **Break Reminder** submenu or Settings. When it expires, Pikachu cheers and plays the bundled `pikachu.wav` sound so you know it is time to step away. The timer runs locally while Pokekute is open; **Test Pikachu Sound** lets you hear the clip first.
- **Pet sounds** — clicking Pikachu with the mouse (without dragging) plays the bundled `pika.wav` clip. The reminder and click sounds have separate playback slots, so one does not cut the other off.
- **Menu-bar controls** — cheer, wink, nap/wake, move to the next perch, perch picker, character picker, break reminder, show/hide, settings, launch at login, about, and quit.
- **Settings window** — character, display, perch, size (small 48 pt / medium 72 pt default / large 96 pt), reactions and sensitivity, nap timeout, idle flourishes, roaming and interval, break reminder duration with countdown and Test Sound, show over full-screen apps, and Launch at Login. Everything applies immediately and persists.
- **Custom characters from images** — choose **Add Character from Image…** in Settings or the menu-bar Character submenu to turn a PNG, JPEG, HEIC, TIFF, or GIF into a character. Pokekute trims the sprite, removes transparency or a plain border background, fits it into 48×48, quantizes its palette, and saves a new `.pokechar` bundle without overwriting existing ones.
- **Custom characters from bundles** — drop `Name.pokechar/character.json` bundles into `~/Library/Application Support/Pokekute/Characters/`, or use **How to Add Characters…** for built-in instructions and a shortcut to the folder. Strict validation with actionable errors keeps Pikachu safe when a bundle is broken. A runnable example, [Ember](Examples/Characters/ember.pokechar/character.json), and an [authoring guide](docs/CHARACTERS.md) ship with the repo.
- **Permission-free and private** — activity is detected from public `CGEventSource` idle ages only; key codes, characters, and pointer coordinates are never read, stored, logged, or sent.

## Requirements

- macOS 14 or later. Built and verified on macOS 26 (arm64) with Swift 6.3 Command Line Tools.
- No Xcode project and no third-party dependencies. Full Xcode is optional; Command Line Tools are enough to build and test.

## Install

### From a packaged build

Build the artifacts with `make dist`, then either:

- Open `dist/Pokekute-1.0.0.dmg` and drag **Pokekute** into **Applications**, or
- Unzip `dist/Pokekute-1.0.0.zip` and move `Pokekute.app` to **Applications**, or
- Run `make install` to copy it to `/Applications` (falling back to `~/Applications` when `/Applications` is not writable).

Then launch Pokekute from Applications or with:

```bash
open -a Pokekute
```

Look for the small Pikachu face in the menu bar. Because the app is ad-hoc signed rather than notarized, the first launch from a downloaded copy may need **System Settings › Privacy & Security › Open Anyway** (or right-click › Open). Builds produced locally on your own Mac launch normally.

### Build and run from source

```bash
git clone <your-repo-url> pokekute
cd pokekute
make app          # builds dist/Pokekute.app with icon, Info.plist, ad-hoc signature
make install      # copies it to /Applications (or ~/Applications)
open -a Pokekute
```

`make app` is also available as `./scripts/build-app.sh`, `make dist` as `./scripts/package.sh`, and `make install` as `./scripts/install.sh`.

## Usage

Click the Pikachu face in the menu bar:

- **Cheer!**, **Wink**, **Take a Nap / Wake Up**, **Move to Next Perch** — quick actions. A manual nap is not interrupted by opening the menu or other activity; only **Wake Up**, **Cheer!**, **Wink**, or a break reminder wakes Pikachu.
- **Perch** — Island · left, Island · right, Corner · bottom left, Corner · bottom right.
- **Character** — pick Pikachu or any valid custom character, **Add Character from Image…**, **How to Add Characters…**, **Reveal Characters Folder…**, and **Reload Characters**.
- **Break Reminder** — start a 15, 30, 45, or 60-minute focus timer (the checkmark shows your saved preference), see the live countdown, stop/dismiss the timer, or **Test Pikachu Sound** (plays `pikachu.wav`). Starting a timer while another is running restarts it with the chosen duration.
- **Hide / Show Pokekute**, **Settings…**, **Launch at Login**.
- **About Pokekute**, **Quit Pokekute**.

The pet is a click-through overlay everywhere except its opaque pixels: clicks on transparent parts pass straight through, clicks on the pet can drag it, it never takes focus, and it joins all Spaces. By default it stays out of full-screen apps; enable **Settings › General › Show over full-screen apps** if you want it visible there too.

### Where things live

- Settings: `UserDefaults` under `com.pokekute.app` (key `pokekute.settings.v1`). Unknown or invalid stored values decode to safe defaults; out-of-range timeouts and reminder durations are snapped to the nearest supported option. The selected break-reminder duration persists; an active countdown itself is in memory and stops if the app quits.
- Custom characters: `~/Library/Application Support/Pokekute/Characters/`
- Built app: `dist/Pokekute.app`; packaged artifacts: `dist/Pokekute-<version>.zip` and `.dmg`.

## Privacy

Pokekute does not ask for Accessibility, Input Monitoring, Screen Recording, or any other permission. Its activity probe samples `CGEventSource.secondsSinceLastEventType` for key-down and mouse-button events in the combined session state and compares only the *ages* of those events to notice new presses and clicks; it never inspects key codes, interpreted characters, cursor position, window titles, or application names. Separately, local mouse handling reads the pointer location to decide whether the cursor is over the pet's opaque pixels and to compute drag movement; those coordinates are never stored, logged, or transmitted. The bundled sound clips (`pikachu.wav` for break reminders, `pika.wav` for clicks on the pet) are played through the default audio output; no microphone or other audio input is accessed. The app has no networking code.

If the probe reports no usable values, the app simply stays in its idle, napping, and roaming behaviour. You can also turn reactions off entirely in **Settings › Behaviour › React to typing and clicks**. With reactions off, Pikachu never shows typing, frenzy, or click animations, but real activity still resets the nap timer so it does not fall asleep while you are actively typing.

## Custom characters

Full format reference and image-import tips: [`docs/CHARACTERS.md`](docs/CHARACTERS.md).

The easiest way to add a character:

1. Open **Settings › Character** (or the menu-bar **Character** submenu).
2. Click **Add Character from Image…** and choose a PNG, JPEG, HEIC, TIFF, or GIF. Transparent PNGs work best; for opaque images a plain uniform border background is removed automatically when it wraps the corners.
3. Pokekute trims the visible sprite, fits it into a 48×48 canvas, reduces it to at most 31 colours plus transparency, adds a gentle two-frame idle bob, saves `<name>.pokechar/character.json` in the Characters folder (never overwriting; repeats get `-2`, `-3`, …), and selects it.

To understand every option, click **How to Add Characters…** in Settings or the Character submenu; it explains all three methods and offers a button to open the Characters folder.

To add a hand-authored bundle instead:

1. Click **Reveal Characters Folder**.
2. Create `MyPet.pokechar/character.json` inside it. Only `idle` is required; other clips fall back automatically.
3. Click **Reload Characters**. Invalid bundles are listed with specific diagnostics and never crash or displace Pikachu.

A complete example is in [`Examples/Characters/ember.pokechar/`](Examples/Characters/ember.pokechar/character.json). Copy that folder into your Characters folder and click **Reload Characters** to see Ember next to Pikachu:

![Ember, the example character](docs/ember-preview.png)

## Build and test

```bash
swift build       # build the core library and app executable (debug)
make test         # run the full test suite
make app          # release build + dist/Pokekute.app
make install      # install to /Applications or ~/Applications
make dist         # build zip and DMG in dist/
make preview      # regenerate docs/preview.png and docs/ember-preview.png
make smoke        # launch the built app, verify its overlay window, and quit
make clean        # remove .build, build, and dist
```

- **Tests:** 214 tests in 14 suites. `PokekuteCoreTests` (171 tests, 11 suites) covers character and loader validation, pixel rendering, mirroring and quarter-turn orientations, the walk run cycle, activity detection, brain transitions and determinism, manual-nap persistence against activity, placement and travel geometry and facing, display resolution, settings decoding, the break-reminder timer and interval clamping, the character library, image-to-character conversion, and the shipped Ember example. `PokekuteAppTests` (43 tests, 3 suites) covers `AppModel` with fake activity/login-item/sound adapters (settings live-apply and persistence, break-reminder start/countdown/sound/cheer/reset, reminder waking a manual nap, forced nap ignoring menu-click activity until Wake Up, bundled `pikachu.wav` and `pika.wav` validity, click sound wiring, travel including quarter-turn orientation, free dragging and clamping, roaming from a dropped position, display fallback, reactions-off naps, character switching, image import with orientation checks and bundle writing, launch-at-login failures), plus opaque-pixel hit testing, overlay window flags/geometry, and the status-menu structure and actions.
- **Command Line Tools note:** Apple Command Line Tools include Swift Testing but not XCTest, and SwiftPM does not add the CLT framework search paths for test targets on CLT-only installs. `make test` detects that setup and passes the right flags; full Xcode installs run plain `swift test`. The test suite uses Swift Testing with a small local `XCTestShim` so the tests stay in familiar XCTAssert style.
- **CLI modes:** the same binary exposes `Pokekute --export-preview <png>`, `Pokekute --export-character-preview <bundle-or-json> <png>`, `Pokekute --export-iconset <dir>`, `Pokekute --version`, and `Pokekute --help`. They run without starting the UI.
- **Smoke test:** `make smoke` (or `scripts/smoke-test.sh <path-to-app>`) launches the app, checks via `CGWindowList` that the pet overlay window is on screen, then asks the app to quit and verifies the process exits.

## Project layout

```
Sources/PokekuteCore/   pure core: behaviour, geometry, character format, rendering, activity parsing
Sources/Pokekute/       AppKit/SwiftUI/SMAppService adapters, overlay, menu bar, settings UI, CLI, bundled WAV sounds
Tests/PokekuteCoreTests/ Swift Testing suites for the pure core (XCTest-style assertions via local shim)
Tests/PokekuteAppTests/  App-model, overlay-window, and status-menu tests with fake adapters
Examples/Characters/    runnable ember.pokechar sample
docs/                   SPEC.md, DESIGN.md, CHARACTERS.md, ARCHITECTURE.md, previews
scripts/                build-app.sh, install.sh, package.sh, smoke-test.sh
```

More detail on the layers and the 30 Hz tick loop: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md). The acceptance contract is [`docs/SPEC.md`](docs/SPEC.md); [`docs/DESIGN.md`](docs/DESIGN.md) records the design ideation pass.

## Limitations

- Ad-hoc signed, not Developer ID signed or notarized; there is no auto-update mechanism.
- Host-architecture release builds only (verified on Apple silicon); no universal-binary target yet and Intel-specific behaviour is unverified.
- Event taps are intentionally out of scope, so reactions are based on aggregate keyboard/click activity rather than per-key left/right paw animation.
- Single pet at a time; music, a custom sound picker/additional audio clips, a character editor/marketplace, and multiple simultaneous pets are not part of v1. Only the bundled `pikachu.wav` and `pika.wav` clips are used.
- Break-reminder countdowns run only while Pokekute is open and do not change macOS Focus / Do Not Disturb settings; quitting or resetting settings cancels an active countdown and muted system audio also mutes the reminder sound.
- Dragging the pet does not play the click sound: `pika.wav` fires on mouse-up only when the pointer stayed within a 4 pt click slop.
- Image import is automatic pixel-art extraction from a still image, not a frame-by-frame animation editor; images with busy backgrounds may need a hand-authored `.pokechar` bundle.
- Requires macOS 14 or later.

## Credits and license

- Inspired by [wayland-bongocat](https://github.com/saatvik333/wayland-bongocat) and the Bongo Cat desktop-pet tradition.
- Built with Swift, AppKit, SwiftUI, CoreGraphics, ImageIO, and ServiceManagement.
- Pokekute is an unofficial fan project and is not affiliated with or endorsed by Nintendo, Creatures, or GAME FREAK. Pokémon and Pikachu are trademarks of their respective owners. The bundled Pikachu art is original procedural pixel art generated by this repository's code; the example Ember character is original art for this project. The bundled sound clips `pikachu.wav` and `pika.wav` were supplied by the project owner.

[MIT License](LICENSE) © 2026 Pokekute contributors
