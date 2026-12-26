# Pokekute

A tiny pixel-art Pikachu that lives beside your MacBook's notch and reacts to your typing.

Pokekute is a native macOS menu-bar companion inspired by [wayland-bongocat](https://github.com/saatvik333/wayland-bongocat) and desktop Bongo Cat pets. It is a single self-contained app: no Dock icon, no third-party runtime dependencies, no Input Monitoring prompt, and no network access. Pikachu is bundled; add your own characters with a JSON `.pokechar` bundle.

![Pokekute preview: every Pikachu clip and frame](docs/preview.png)

## Features

- **Animated Pikachu** — original 48×48 palette-indexed pixel art with idle breathing, blinking, ear twitches, winks, tail wags, cheer, typing, frenzy, sleep, and walk clips, all rendered with crisp nearest-neighbour scaling.
- **Typing and clicking reactions** — key presses switch to the typing animation; sustained rapid typing (configurable: 5, 8, or 12 presses per second) triggers a frenzy with hysteresis; mouse clicks get a cheerful hop. Activity wakes Pikachu from a nap.
- **Idle life** — a seeded random schedule keeps Pikachu blinking, twitching, wagging, and winking while you are away. It falls asleep after 3 minutes of inactivity by default (configurable or disabled).
- **Notch-aware placement** — sits on either side of the MacBook notch using public `NSScreen` safe-area APIs, or in the bottom-left / bottom-right corner of the visible screen area. On displays without a notch, island perches show a simulated black pill that Pikachu can walk behind.
- **Perch travel and roaming** — changing perch animates a stroll along the screen perimeter; optional roaming moves to the next perch every 90 seconds by default (never while asleep).
- **Menu-bar controls** — cheer, wink, nap/wake, move to the next perch, perch picker, character picker, show/hide, settings, launch at login, about, and quit.
- **Settings window** — character, display, perch, size (small / medium / large), reactions and sensitivity, nap timeout, idle flourishes, roaming and interval, show over full-screen apps, and Launch at Login. Everything applies immediately and persists.
- **Custom characters** — drop `Name.pokechar/character.json` bundles into `~/Library/Application Support/Pokekute/Characters/`. Strict validation with actionable errors keeps Pikachu safe when a bundle is broken. A runnable example, [Ember](Examples/Characters/ember.pokechar/character.json), and an [authoring guide](docs/CHARACTERS.md) ship with the repo.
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

- **Cheer!**, **Wink**, **Take a Nap / Wake Up**, **Move to Next Perch** — quick actions.
- **Perch** — Island · left, Island · right, Corner · bottom left, Corner · bottom right.
- **Character** — Pikachu plus every valid custom character.
- **Hide / Show Pokekute**, **Settings…**, **Launch at Login**.
- **About Pokekute**, **Quit Pokekute**.

The pet is a click-through overlay: it never takes focus, never steals clicks, and joins all Spaces. By default it stays out of full-screen apps; enable **Settings › General › Show over full-screen apps** if you want it visible there too.

### Where things live

- Settings: `UserDefaults` under `com.pokekute.app` (key `pokekute.settings.v1`). Unknown or invalid stored values decode to safe defaults; out-of-range timeouts are snapped to the nearest supported option.
- Custom characters: `~/Library/Application Support/Pokekute/Characters/`
- Built app: `dist/Pokekute.app`; packaged artifacts: `dist/Pokekute-<version>.zip` and `.dmg`.

## Privacy

Pokekute does not ask for Accessibility, Input Monitoring, Screen Recording, or any other permission. It samples `CGEventSource.secondsSinceLastEventType` for key-down and mouse-button events in the combined session state. The app compares only the *ages* of those events to notice new presses and clicks. It never inspects key codes, interpreted characters, cursor position, window titles, or application names, and it has no networking code.

If the probe reports no usable values, the app simply stays in its idle, napping, and roaming behaviour. You can also turn reactions off entirely in **Settings › Behaviour › React to typing and clicks**. With reactions off, Pikachu never shows typing, frenzy, or click animations, but real activity still resets the nap timer so it does not fall asleep while you are actively typing.

## Custom characters

Full format reference: [`docs/CHARACTERS.md`](docs/CHARACTERS.md).

1. In **Settings › Character** (or the menu-bar **Character** submenu), click **Reveal Characters Folder**.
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

- **Tests:** 173 tests in 12 suites. `PokekuteCoreTests` (150 tests, 9 suites) covers character and loader validation, pixel rendering, activity detection, brain transitions and determinism, placement and travel geometry, display resolution, settings decoding, the character library, and the shipped Ember example. `PokekuteAppTests` (23 tests, 3 suites) covers `AppModel` with fake activity/login-item adapters (settings live-apply and persistence, travel, display fallback, reactions-off naps, character switching, launch-at-login failures), plus the overlay window flags/geometry and the status-menu structure and actions.
- **Command Line Tools note:** Apple Command Line Tools include Swift Testing but not XCTest, and SwiftPM does not add the CLT framework search paths for test targets on CLT-only installs. `make test` detects that setup and passes the right flags; full Xcode installs run plain `swift test`. The test suite uses Swift Testing with a small local `XCTestShim` so the tests stay in familiar XCTAssert style.
- **CLI modes:** the same binary exposes `Pokekute --export-preview <png>`, `Pokekute --export-character-preview <bundle-or-json> <png>`, `Pokekute --export-iconset <dir>`, `Pokekute --version`, and `Pokekute --help`. They run without starting the UI.
- **Smoke test:** `make smoke` (or `scripts/smoke-test.sh <path-to-app>`) launches the app, checks via `CGWindowList` that the pet overlay window is on screen, then asks the app to quit and verifies the process exits.

## Project layout

```
Sources/PokekuteCore/   pure core: behaviour, geometry, character format, rendering, activity parsing
Sources/Pokekute/       AppKit/SwiftUI/SMAppService adapters, overlay, menu bar, settings UI, CLI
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
- Single pet at a time; drag-to-move, audio, a character editor/marketplace, and multiple simultaneous pets are not part of v1.
- Requires macOS 14 or later.

## Credits and license

- Inspired by [wayland-bongocat](https://github.com/saatvik333/wayland-bongocat) and the Bongo Cat desktop-pet tradition.
- Built with Swift, AppKit, SwiftUI, CoreGraphics, ImageIO, and ServiceManagement.
- Pokekute is an unofficial fan project and is not affiliated with or endorsed by Nintendo, Creatures, or GAME FREAK. Pokémon and Pikachu are trademarks of their respective owners. The bundled Pikachu art is original procedural pixel art generated by this repository's code; the example Ember character is original art for this project.

[MIT License](LICENSE) © 2026 Pokekute contributors
