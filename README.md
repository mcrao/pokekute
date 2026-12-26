<div align="center">

# Pokekute

### A tiny pixel-art Pikachu that lives beside your MacBook notch

A native macOS menu-bar companion that reacts to your typing, runs around your screen, naps when you tell it to, reminds you to take a break, and lets you bring your own pixel-art characters.

[![Typing SVG](https://readme-typing-svg.demolab.com?font=JetBrains+Mono&weight=600&size=21&pause=1200&color=FFCB05&center=true&vCenter=true&width=680&lines=Typing+reactions+%E2%80%A2+Perch+running+%E2%80%A2+Break+reminders;Drag+it+anywhere+%E2%80%A2+Add+characters+from+images;No+permissions+%E2%80%A2+No+network+%E2%80%A2+Native+macOS)](https://github.com/mcrao/pokekute)

[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-FFCB05?style=flat-square&labelColor=2B1D18)](https://github.com/mcrao/pokekute)
[![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-F05138?style=flat-square&labelColor=2B1D18)](https://github.com/mcrao/pokekute)
[![Version 1.0.0](https://img.shields.io/badge/version-1.0.0-3FB950?style=flat-square&labelColor=2B1D18)](https://github.com/mcrao/pokekute)
[![License MIT](https://img.shields.io/badge/license-MIT-58A6FF?style=flat-square&labelColor=2B1D18)](LICENSE)

[![CI](https://github.com/mcrao/pokekute/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/mcrao/pokekute/actions/workflows/ci.yml)
[![Tests 214 passing](https://img.shields.io/badge/tests-214%20passing-3FB950?style=flat-square&labelColor=2B1D18)](#build-test-and-package)
[![Runtime dependencies 0](https://img.shields.io/badge/runtime%20deps-0-FFCB05?style=flat-square&labelColor=2B1D18)](#requirements)
[![No permissions](https://img.shields.io/badge/permissions-none-FFCB05?style=flat-square&labelColor=2B1D18)](#privacy-and-security)

[![Stars](https://img.shields.io/github/stars/mcrao/pokekute?style=flat-square&label=stars&labelColor=2B1D18&color=F7C948)](https://github.com/mcrao/pokekute/stargazers)
[![Forks](https://img.shields.io/github/forks/mcrao/pokekute?style=flat-square&label=forks&labelColor=2B1D18&color=F7C948)](https://github.com/mcrao/pokekute/forks)
[![Issues](https://img.shields.io/github/issues/mcrao/pokekute?style=flat-square&label=issues&labelColor=2B1D18&color=F7C948)](https://github.com/mcrao/pokekute/issues)
[![Last commit](https://img.shields.io/github/last-commit/mcrao/pokekute?style=flat-square&label=last%20commit&labelColor=2B1D18&color=F7C948)](https://github.com/mcrao/pokekute/commits/main)
[![Repo size](https://img.shields.io/github/repo-size/mcrao/pokekute?style=flat-square&label=repo%20size&labelColor=2B1D18&color=F7C948)](https://github.com/mcrao/pokekute)

<img src="docs/preview.png" width="430" alt="Pokekute preview: every built-in Pikachu clip and frame, including idle, blink, ears, wink, tail wag, cheer, typing, frenzy, sleep and the four-frame side-view run cycle">

<sub>Built-in Pikachu: every clip and frame. Generated from the same procedural pixel art the app renders — run <code>make preview</code> to rebuild it.</sub>

</div>

---

## Table of contents

- [Why Pokekute?](#why-pokekute)
- [Preview](#preview)
- [Features](#features)
- [Current status: what works today](#current-status-what-works-today)
- [Requirements](#requirements)
- [Install](#install)
- [Quick start](#quick-start)
- [Menu-bar reference](#menu-bar-reference)
- [Settings reference](#settings-reference)
- [Everyday use](#everyday-use)
- [Break reminders and sounds](#break-reminders-and-sounds)
- [Custom characters](#custom-character-guide)
- [Command line](#command-line)
- [How it works](#how-it-works)
- [Privacy and security](#privacy-and-security)
- [Build, test and package](#build-test-and-package)
- [Troubleshooting and FAQ](#troubleshooting-and-faq)
- [Roadmap and ideas](#roadmap-and-ideas-not-yet-implemented)
- [Project activity](#project-activity)
- [Contributing](#contributing)
- [Credits and license](#credits-and-license)

---

## Why Pokekute?

Pokekute started as a macOS take on [wayland-bongocat](https://github.com/saatvik333/wayland-bongocat) and desktop Bongo Cat pets: a tiny character that keeps you company while you work. It is more than a static overlay — it is a small, self-contained companion that:

- **Reacts while you type** with a typing animation, a rapid-typing frenzy, and a cheerful hop on clicks.
- **Has its own life** with blinking, ear twitches, tail wags, winks, natural naps, and a sunny little personality.
- **Runs around your screen** between notch-side islands and bottom corners with a four-frame side-profile run cycle, turning on vertical stretches so it always faces where it is going.
- **Can be picked up and put down** — drag it anywhere on any display; its next move starts from where you dropped it.
- **Reminds you to take a break** after a 15, 30, 45, or 60-minute focus stretch, with Pikachu's own bundled sound.
- **Lets you add characters** from an image with one click, or from a documented, strictly validated `.pokechar` bundle format.
- **Stays out of your way and respects your privacy** — no Dock icon, no network access, no Input Monitoring, Accessibility, Screen Recording, or microphone permission.

It is a native Swift/AppKit/SwiftUI app built with Swift Package Manager, with a pure, testable core and no third-party runtime dependencies.

> **Tip:** New here? Jump to [Quick start](#quick-start) to get running in under a minute, or [Install](#install) for the packaged build.

---

## Preview

<div align="center">

<img src="docs/ember-preview.png" width="430" alt="Ember, the example custom character: a 24×24 fire spirit pixel-art character with idle, tail wag, cheer, typing and sleep clips">

<sub>Ember, the runnable example custom character in <a href="Examples/Characters/ember.pokechar/character.json"><code>Examples/Characters/</code></a>.</sub>

</div>

Pokekute's built-in Pikachu is original 48×48 palette-indexed pixel art, generated procedurally in Swift. The full contact sheet at the top shows every clip and frame. The run cycle is a four-frame side-profile animation — crouch, push-off, airborne stretch, and landing — and the app mirrors and rotates it to match the direction of travel.

A few things to look for while using it:

- Type in any app and Pikachu switches to its typing clip; keep up a fast burst and it enters a sweaty, bolt-throwing frenzy.
- Click on Pikachu and it hops; drag it and it follows your pointer instead.
- Change perches or wait for roaming and it runs around the perimeter of the display, passing behind the notch or the simulated pill and turning 90° down or up each screen edge.
- Tap **Break Reminder** in the menu bar and pick a duration; when time is up, Pikachu wakes up, cheers, and plays `pikachu.wav`.
- Click Pikachu without dragging and it plays `pika.wav`.
- Add your own sprite from an image and it joins the Character picker alongside Pikachu and Ember.

---

## Features

### Character and animation

- **Original built-in Pikachu** — 48×48 palette-indexed pixel art with 35 frames across ten semantic clips: `idle`, `blink`, `ears`, `wink`, `tailWag`, `cheer`, `typing`, `frenzy`, `sleep`, and `walk`.
- **Four-frame side-view run cycle** — `walk` is a true full-body run: crouch, push-off, stretched airborne leap, and landing, with ears swept back and tail trailing. The run is mirrored when travelling left and rotated a quarter turn on vertical stretches: clockwise down the right edge, counterclockwise down the left edge, with matching upward turns.
- **Crisp pixel rendering** — nearest-neighbour scaling at every size, with cached rendered frames per character, frame, and orientation.
- **Three sizes** — small (48 pt), medium (72 pt, default), and large (96 pt). The same size ladder applies to built-in, custom, and imported characters.
- **Custom characters** — add characters from images or `.pokechar` bundles. Missing optional clips fall back gracefully through documented chains, so a minimal character needs only one `idle` animation.

### Reactions and behaviour

- **Typing reactions** — keyboard activity switches Pikachu to its typing loop. Rapid typing within a one-second rolling window triggers frenzy; it calms down with hysteresis once the typing rate drops.
- **Click reactions** — mouse clicks anywhere trigger a cheerful hop, and clicks on Pikachu itself also play `pika.wav`.
- **Configurable sensitivity** — choose Relaxed (12 presses/s), Balanced (8 presses/s, default), or Energetic (5 presses/s) for the frenzy threshold.
- **Idle life** — a seeded random schedule keeps Pikachu blinking, twitching its ears, wagging its tail, and winking while you are away. Idle flourishes can be turned off in Settings.
- **Natural naps** — after 3 minutes without activity by default (configurable to 1, 3, 5, or 15 minutes, or Never), Pikachu falls asleep. Natural naps wake on activity.
- **Manual naps** — **Take a Nap** puts Pikachu to sleep and it stays asleep through keyboard and mouse activity, including opening the menu-bar menu, until you choose **Wake Up**, or an explicit **Cheer!** / **Wink**, or a break reminder expires. This is deliberate: opening the menu to click Wake Up should not wake Pikachu first.
- **Reactions can be disabled** — turn off **React to typing and clicks** and Pikachu stays in idle/sleep/roam behaviour without typing, frenzy, or click reactions; real activity still keeps the nap timer fresh so it does not fall asleep while you are typing.

### Placement, travel, and dragging

- **Notch-aware perches** — tucks beside the MacBook notch using public `NSScreen` safe-area APIs (`safeAreaInsets`, `auxiliaryTopLeftArea`, `auxiliaryTopRightArea`), with no private APIs. Perches are Island · left, Island · right, Corner · bottom left, and Corner · bottom right.
- **Simulated pill on non-notched displays** — on a display without a hardware notch, island perches show a small black pill at top centre. Pikachu passes behind it while travelling.
- **Perimeter travel** — changing perch or moving to the next perch runs along the screen perimeter: up to the top strip, across, then down to the destination, eased over roughly 0.65–3.8 seconds depending on distance.
- **Roaming** — optional (on by default, every 90 seconds) and follows a clockwise tour of the four perches: Island · left → Island · right → Corner · bottom right → Corner · bottom left → Island · left. Pikachu does not roam while asleep, already travelling, or being dragged; the roam countdown restarts after a drag ends.
- **Drag it anywhere** — grab Pikachu on its opaque pixels and drag it freely. It can cross onto another display, and its position is clamped to the display under its centre. The next manual or automatic move starts from the dropped position and runs to the next perch; the simulated pill is hidden while Pikachu sits at a free dragged position.
- **Drag details** — dragging cancels an in-flight travel. Changing size, display, or connected-screen geometry clears the free position and snaps Pikachu back to its planned perch. A click without movement leaves it on its perch. Transparent pixels stay click-through.
- **Display selection** — choose a display in Settings or let Automatic prefer a built-in notched display, then the main display. Disconnecting the chosen display falls back to Automatic and re-plans placement.
- **Full-screen control** — the pet stays out of full-screen Spaces by default; enable **Settings › General › Show over full-screen apps** to keep it visible there.

### Break reminders and sounds

- **Focus timer with 15, 30, 45, or 60-minute options** — start it from the menu-bar **Break Reminder** submenu or from **Settings › Break Reminder**. The default is 30 minutes and your chosen duration persists.
- **Live countdown** — running timers show `Next break in m:ss` in Settings and in the menu submenu, with Stop/Dismiss controls.
- **Pikachu wakes you up** — when time expires, Pikachu queues a cheer (waking naturally or manually asleep Pikachu), plays `pikachu.wav` once, and shows a finished state until you dismiss or restart it.
- **Bundled sounds** — `pikachu.wav` (~1.05 s) plays for the break reminder and **Test Pikachu Sound**; `pika.wav` (~0.47 s) plays when you click Pikachu without dragging. Both are bundled 44.1 kHz mono 16-bit PCM WAVs and play through the default audio output via `NSSound`.
- **Separate sound slots** — the reminder and click clips can overlap without cutting each other off. Missing or unreadable clips fail silently without crashing.
- **Quiet drags** — dragging the pet does not play `pika.wav`; the click sound fires on mouse-up only when the pointer stayed within a 4 pt click slop.
- **Local only** — the timer runs only while Pokekute is open, is in memory only, and does not change macOS Focus / Do Not Disturb settings.

### Menu bar and settings

- **Menu-bar-only app** (`LSUIElement`) — no Dock icon, no ordinary app window until you open Settings or About.
- **Status menu** — quick actions (Cheer!, Wink, Take a Nap / Wake Up, Move to Next Perch), Perch picker, Character picker with add/help/reveal/reload actions, Break Reminder submenu, Hide/Show Pokekute, Settings…, Launch at Login, About Pokekute, and Quit Pokekute.
- **SwiftUI settings window** — Character, Placement, Behaviour, Break Reminder, and General sections. Every change applies immediately and persists.
- **Launch at Login** — uses `SMAppService.mainApp` and reports failure gracefully without corrupting saved preferences.
- **Safe persistence** — settings live in `UserDefaults` under `com.pokekute.app` (key `pokekute.settings.v1`). Unknown, missing, or mistyped fields decode to safe defaults per field; out-of-range numeric values snap to the nearest supported option.

### Custom characters

- **Add Character from Image…** — choose a PNG, JPEG, HEIC, TIFF, or GIF in Settings or the menu-bar Character submenu. Pokekute handles transparency or a plain border background, trims and fits the sprite into a 48×48 canvas, quantizes it deterministically to at most 31 opaque colours plus transparency, adds a two-frame idle bob, saves a new `.pokechar` bundle, reloads the library, and selects the new character.
- **Never overwrites** — importing a filename whose slug already exists creates a unique id such as `spark-fox-2`, `spark-fox-3`, and so on. Existing bundles and invalid bundles are left alone.
- **Drop-in `.pokechar` bundles** — put `Name.pokechar/character.json` folders into `~/Library/Application Support/Pokekute/Characters/` and click **Reload Characters**. Invalid bundles are listed with specific diagnostics and never displace Pikachu or another valid character.
- **Built-in guidance** — **How to Add Characters…** explains image import, dropping in bundles, and authoring/tweaking bundles, with a button to open the Characters folder.
- **Runnable example** — [Ember, a 24×24 fire spirit](Examples/Characters/ember.pokechar/character.json), ships with the repo; full format reference is in [`docs/CHARACTERS.md`](docs/CHARACTERS.md).

### Command line and packaging

- **CLI modes** — the same binary exports preview contact sheets, character previews, and an `.iconset` without launching the UI, and reports its version/help.
- **Build and packaging scripts** — `make app` builds an ad-hoc-signed `dist/Pokekute.app` with icon, `Info.plist`, and bundled sounds; `make dist` creates `Pokekute-1.0.0.zip` and `Pokekute-1.0.0.dmg`; `make install` installs to `/Applications` (or `~/Applications`).
- **Smoke test** — `make smoke` launches the built app, verifies via `CGWindowList` that the overlay window is on screen, and asks it to quit cleanly.

### Privacy and quality

- **No permission prompts** — activity detection reads only `CGEventSource` idle ages; no key codes, interpreted characters, cursor position history, window titles, or application names are collected. Local pointer location is read transiently for opaque-pixel click-through and drag handling.
- **No network, no telemetry** — the app has no networking code.
- **Untrusted character files stay untrusted** — bundle size and dimensions are bounded before decoding; nothing in `character.json` can run code or read outside the Characters folder.
- **Tested** — 214 tests in 14 suites cover the pure core and the app shell. See [Build, test and package](#build-test-and-package).

---

## Current status: what works today

This is the v1 feature set as shipped in this repository. The short version: the core companion experience works end to end on macOS 14+.

| Area | Status |
| --- | --- |
| Built-in Pikachu art, all ten clips, four-frame run cycle, mirroring and 90° vertical turning | ✅ Works |
| Typing, frenzy, click reactions, idle flourishes, natural naps | ✅ Works |
| Manual **Take a Nap** / **Wake Up**; manual naps ignore activity until woken explicitly or by a break reminder | ✅ Works |
| Four perches, notch/simulated-pill geometry, display selection and fallback, perimeter travel, clockwise roaming | ✅ Works |
| Dragging on opaque pixels, clamping, crossing displays, next move from dropped position | ✅ Works |
| Break reminder (15/30/45/60 min), countdown, stop/dismiss, test sound, `pikachu.wav` | ✅ Works |
| Pet click sound, `pika.wav`, mouse-up click detection | ✅ Works |
| Add Character from Image…, `.pokechar` bundles, example Ember character, reload and diagnostics | ✅ Works |
| Settings window, status menu, launch at login, persistence with safe fallbacks | ✅ Works |
| CLI preview/icon exports, `make app`, `make install`, `make dist`, `make test`, `make smoke` | ✅ Works |
| Core and app test suites (214 tests, 14 suites) | ✅ Passing |
| GitHub Actions CI running tests and app build on macOS | ✅ Configured |

### Not yet included / out of scope

| Area | Current limitation |
| --- | --- |
| Multiple pets | One pet is shown at a time. |
| Audio | Only the bundled `pikachu.wav` break reminder and `pika.wav` click clips are available. There is no music, custom sound picker, mic input, or additional voice clips. |
| Break-reminder persistence | The chosen duration persists, but an active countdown is in memory only: quitting or resetting settings cancels it. The timer does not change macOS Focus / Do Not Disturb. |
| Manual naps | Explicit **Cheer!** and **Wink** commands can still wake a manual nap; ordinary activity cannot. |
| Image import | It extracts a single still sprite into a two-frame idle bob. It is not a frame-by-frame animation extractor, and busy photo backgrounds are kept as part of the sprite. |
| Drama and editing | No character editor, frame editor, marketplace, or downloadable character store. |
| Input taps | No event taps, Input Monitoring, per-key left/right paw animation, or keyboard/streaming integrations. Reactions are aggregate activity based. |
| Distribution | Ad-hoc signed only — not Developer ID signed or notarized; no auto-update; no universal binary yet (verified on Apple silicon; Intel-specific behaviour unverified). |
| Custom audio | Replacing the bundled sounds requires rebuilding the app; there is no runtime import for `.wav` files. |
| Window/UI | No Dock icon, no pet window controls beyond dragging, and no theme editor for the app UI. |

---

## Requirements

- **macOS 14 (Sonoma) or later.**
- **Apple silicon Mac** for tested release builds (macOS 26, arm64, Swift 6.3 Command Line Tools). The source is plain Swift 5.9-compatible Swift Package Manager code; Intel-specific behaviour is currently unverified.
- **Xcode or Command Line Tools.** Full Xcode is optional. Command Line Tools are enough to build, test, and package; `make test` adds the Swift Testing framework search paths needed on CLT-only installs.
- **No third-party runtime dependencies and no Xcode project.** Swift Package Manager only (`Package.swift`).
- **No special permissions.** No Accessibility, Input Monitoring, Screen Recording, microphone, or network access.

Check your toolchain:

```bash
swift --version
xcode-select -p
```

---

## Install

### Option 1 — From a packaged build

Build the distributable artifacts with:

```bash
make dist
```

Then choose one:

- Open `dist/Pokekute-1.0.0.dmg` and drag **Pokekute** into **Applications**, or
- Unzip `dist/Pokekute-1.0.0.zip` and move `Pokekute.app` to **Applications**, or
- Run `make install` to copy the built app to `/Applications` (falling back to `~/Applications` when `/Applications` is not writable).

Launch it from Applications, or with:

```bash
open -a Pokekute
```

Look for the small Pikachu face in the menu bar. There is no Dock icon by design.

> **First-launch note:** Builds are ad-hoc signed rather than Developer ID signed/notarized. A copy downloaded from the internet may need **System Settings › Privacy & Security › Open Anyway** (or right-clicking the app and choosing **Open**). Builds produced locally on your own Mac launch normally.

Verify a packaged or installed build:

```bash
codesign --verify --deep --strict /Applications/Pokekute.app
```

### Option 2 — Build and run from source

```bash
git clone https://github.com/mcrao/pokekute.git
cd pokekute
make app          # release build + dist/Pokekute.app (icon, Info.plist, sounds, ad-hoc signature)
make install      # copy to /Applications (or ~/Applications)
open -a Pokekute
```

Run the tests before or after:

```bash
make test
```

`make` with no target builds the app bundle because `app` is the default goal. `make app` is the same as `./scripts/build-app.sh`; `make dist` is `./scripts/package.sh`; `make install` is `./scripts/install.sh`.

### Uninstall

```bash
rm -rf /Applications/Pokekute.app
rm -rf "$HOME/Library/Application Support/Pokekute"
defaults delete com.pokekute.app 2>/dev/null || true
```

Quit Pokekute from the menu bar first. Removing the Application Support folder deletes custom characters; settings live in `UserDefaults` under `com.pokekute.app`.

---

## Quick start

1. **Launch Pokekute.** A Pikachu face appears in the menu bar. Pikachu itself sits beside your notch (or at the top centre on a display without a notch, behind a simulated black pill).
2. **Type or click.** Type in any app to see the typing animation; type fast enough to trigger frenzy; click anywhere for a cheerful hop.
3. **Try a perch.** Open the menu-bar icon and choose **Perch › Corner · bottom right**. Pikachu runs up, across, and down the screen edge, turning to face its direction of travel.
4. **Drag it.** Press on Pikachu's opaque pixels and drag it wherever you want, even to another display. Release it; it stays put until you move it again, roam, or choose a perch.
5. **Take a nap and wake it.** Choose **Take a Nap**. Opening the menu again to choose **Wake Up** does not wake it prematurely; only **Wake Up** (or **Cheer!**, **Wink**, or a finished break reminder) does.
6. **Set a break reminder.** Choose **Break Reminder › Start 30-Minute Reminder**. Watch the countdown in the submenu or in **Settings › Break Reminder**; when time is up Pikachu cheers and plays `pikachu.wav`.
7. **Add a character.** Open **Settings › Character › Add Character from Image…**, pick a transparent PNG sprite, and it appears in the Character picker and menu.

---

## Menu-bar reference

Click the Pikachu face in the menu bar. On macOS, the Settings and Quit items also have keyboard shortcuts shown in the menu.

| Menu item | What it does |
| --- | --- |
| **Cheer!** | Queues the cheer animation; wakes a sleeping Pikachu (including a manual nap). |
| **Wink** | Queues the wink animation; wakes a sleeping Pikachu. |
| **Take a Nap / Wake Up** | Toggles a manual nap. A manual nap ignores keyboard, mouse, and typing activity until woken explicitly or by a break reminder. |
| **Move to Next Perch** | Starts travel to the next perch in the clockwise tour and remembers that perch as the current one. |
| **Perch** | Pick Island · left, Island · right, Corner · bottom left, or Corner · bottom right. Changing perch (or selecting another) travels along the perimeter from Pikachu's current position. |
| **Character** | Pick Pikachu or any valid custom character; **Add Character from Image…**; **How to Add Characters…**; **Reveal Characters Folder…**; **Reload Characters**. |
| **Break Reminder** | Start a 15, 30, 45, or 60-minute reminder (checkmark shows the saved preference). While running, shows `Next break in m:ss` and **Stop Break Reminder**; when finished, shows **Time for a Break!** and **Dismiss Break Reminder**. **Test Pikachu Sound** plays `pikachu.wav`. Starting a timer while one is running restarts it with the chosen duration. |
| **Hide Pokekute / Show Pokekute** | Hides or restores the pet overlay. Hiding the pet also hides the pill and suppresses roaming; a running break timer keeps counting down, and its sound still plays when it ends. |
| **Settings…** <kbd>⌘</kbd><kbd>,</kbd> | Opens the SwiftUI settings window. |
| **Launch at Login** | Toggles launch at login via `SMAppService.mainApp`; failures are reported and the saved preference is reverted. |
| **About Pokekute** | Opens the standard About panel with the privacy note. |
| **Quit Pokekute** <kbd>⌘</kbd><kbd>Q</kbd> | Quits; active timers are in memory only and do not survive a restart. |

---

## Settings reference

Settings apply immediately and persist. Defaults are shown in bold where relevant.

### Character

| Control | Details |
| --- | --- |
| **Character** picker | Pikachu plus every valid `.pokechar` bundle found in `~/Library/Application Support/Pokekute/Characters/`. |
| **Add Character from Image…** | Convert a PNG, JPEG, HEIC, TIFF, or GIF into a 48×48 character bundle and select it. Never overwrites an existing bundle. |
| **How to Add Characters…** | Opens guidance for all three authoring paths and offers to open the Characters folder. |
| **Reveal Characters Folder** | Creates (if needed) and opens the Characters folder in Finder. |
| **Reload Characters** | Re-reads bundles and lists any load errors in the section. |
| Load/import errors | Shown inline with an orange warning; invalid bundles never displace a valid character. |

### Placement

| Control | Options / default | Details |
| --- | --- | --- |
| **Perch** | Island · left (**default**), Island · right, Corner · bottom left, Corner · bottom right | Changing perch travels from Pikachu's current position (free-dragged or perched). |
| **Display** | Automatic (**default**) or a connected display by name | Automatic prefers a built-in notched display, then the main display. |
| **Size** | Small 48 pt, Medium 72 pt (**default**), Large 96 pt | Applies to built-in, custom, and imported characters. Size changes snap to the planned perch without travel. |

### Behaviour

| Control | Options / default | Details |
| --- | --- | --- |
| **React to typing and clicks** | On (**default**) / Off | When off, Pikachu never shows typing, frenzy, or click animations; real activity still resets the nap timer. |
| **Sensitivity** | Relaxed (12 presses/s), Balanced (8 presses/s, **default**), Energetic (5 presses/s) | Frenzy threshold within the rolling one-second window; calm thresholds have hysteresis (6 / 4 / 3). Disabled when reactions are off. |
| **Take a nap** | Never, After 1 minute, After 3 minutes (**default**), After 5 minutes, After 15 minutes | Inactivity timeout for a natural nap. Activity wakes a natural nap. |
| **Idle flourishes** | On (**default**) / Off | Blinks, ear twitches, tail wags, and winks on a seeded random schedule while idle. |
| **Roam between perches** | On (**default**) / Off | Moves to the next perch automatically when the interval elapses; never while asleep, travelling, or dragging. |
| **Roam interval** | Every 30 seconds, Every 90 seconds (**default**), Every 3 minutes, Every 5 minutes | Countdown restarts after a drag ends. Disabled when roaming is off. |

### Break Reminder

| Control | Details |
| --- | --- |
| **Remind me after** | 15 minutes, 30 minutes (**default**), 45 minutes, or 60 minutes. Disabled while a timer is running. |
| **Start Timer / Stop Timer / Dismiss** | Starts the countdown, stops a running one, or dismisses the finished state. |
| **Test Pikachu Sound** | Plays the bundled `pikachu.wav` immediately. |
| Status | Idle hint, `Next break in m:ss` while running, or `Time for a break! Pikachu sounded the alarm.` when finished. |

### General

| Control | Details |
| --- | --- |
| **Show over full-screen apps** | Off by default. Adds `.fullScreenAuxiliary` to both overlay panels; otherwise the pet stays out of full-screen Spaces. |
| **Launch at Login** | Off by default. Uses `SMAppService.mainApp`; failure messages appear inline. |
| **Reset to Defaults** | Restores all preferences to defaults, stops any active break reminder, resets the break duration to 30 minutes, and reverts Launch at Login to off. Custom characters on disk are not deleted. |

### Where settings live

- Bundle identifier: `com.pokekute.app`
- `UserDefaults` suite: standard, key `pokekute.settings.v1`
- Unknown or missing fields decode to safe defaults; out-of-range `napTimeout`, `roamInterval`, and `breakReminderInterval` values are snapped to the nearest supported option (ties prefer the longer duration).
- Persisted fields: character, perch, display, size, reactions, sensitivity, nap timeout, idle flourishes, roaming, roam interval, show over full screen, launch at login, and break-reminder duration. The active break countdown, hidden/shown state, and free-dragged position are in memory only and reset when the app restarts.

---

## Everyday use

### Typing and clicking

Pokekute polls public `CGEventSource` idle ages at 30 Hz and converts them into key-press and click counts. There are no event taps and no Input Monitoring permission prompt.

- Typing switches to the `typing` loop for a short linger; sustained rapid typing triggers `frenzy` with hysteresis.
- Clicks anywhere trigger a cheerful `cheer` hop.
- If the probe reports unavailable values, Pikachu stays in idle/sleep/roam behaviour.
- Clicking Pikachu itself plays `pika.wav` on mouse-up when you did not drag it. With reactions on, that click is also seen by the activity probe and can trigger the cheerful hop.

### Napping

- **Natural nap:** after the configured inactivity timeout, Pikachu sleeps. Keyboard/click activity wakes it.
- **Manual nap:** **Take a Nap** makes Pikachu sleep through ordinary activity. Opening the menu bar to find **Wake Up** is itself a click and does not wake it. **Wake Up** toggles it back to awake; **Cheer!** and **Wink** also explicitly wake it; a break reminder expiring wakes it to remind you.
- Manual naps do not turn into natural naps and ignore the natural-nap timeout. Waking resets the inactivity timer. Switching characters preserves the current nap state.

### Moving and dragging

- Pikachu is click-through everywhere except its opaque pixels. Clicking a transparent corner falls through to whatever is behind it.
- Drag an opaque pixel to move Pikachu. Dragging cancels travel, clamps to the display under its centre, and can switch the active display when you drag across screens. A plain click without movement leaves it on its perch.
- The next **Move to Next Perch**, perch change, or roam starts from the dropped position and clears the free position. Changing size, display, or connected-screen geometry clears the free position and snaps to the planned perch.
- While Pikachu sits at a free dragged position the simulated island pill is hidden. Travel and island-perch placement show it again when appropriate.

### Perches and travel

- **Island · left / right** tuck against a hardware notch or the simulated black pill at top centre on non-notched displays.
- **Corner · bottom left / right** stay inside the visible frame with margins, avoiding the Dock and menu bar.
- Travel follows the perimeter: up to the top strip, across, then down to the destination. Pikachu faces left or right on horizontal stretches, and turns 90° to face down or up a screen edge on vertical stretches.
- The pet window blindly joins all Spaces and stays out of full-screen Spaces by default.

### Display changes

- **Settings › Placement › Display** selects Automatic or a specific display.
- Automatic resolves to a built-in notched display first, then the main display.
- Disconnecting the chosen display falls back to Automatic and re-plans on the new display without restarting.
- Screen parameter changes (resolution, arrangement, notch/safe areas) re-plan placement; `NSWorkspace.didWakeNotification` resets activity detection and refreshes geometry.

---

## Break reminders and sounds

### How reminders work

1. Pick a duration in **Settings › Break Reminder** or click a duration directly in the menu-bar **Break Reminder** submenu: 15, 30, 45, or 60 minutes.
2. Starting a timer while one is already running restarts it with the chosen duration and remembers that duration as your preference.
3. While running, the Settings section shows `Next break in m:ss` and the menu submenu shows the same countdown plus **Stop Break Reminder**. The picker is disabled while running to avoid ambiguity.
4. When the countdown reaches zero, Pikachu wakes (if naturally or manually asleep), queues its cheer animation, and plays `pikachu.wav` once. The reminder enters a finished state showing **Time for a Break!**; choose **Dismiss Break Reminder** in the menu or **Dismiss** in Settings, or start another timer.
5. **Reset to Defaults** stops any active countdown and restores the 30-minute default. Quitting also drops the active countdown; the chosen duration persists.

### Bundled sound clips

| Clip | File | Used for | Length |
| --- | --- | --- | --- |
| Pikachu reminder | `pikachu.wav` | Break reminder expiry and **Test Pikachu Sound** | ~1.05 s |
| Pika click | `pika.wav` | Clicking Pikachu without dragging (mouse-up within 4 pt) | ~0.47 s |

Both are 44.1 kHz, mono, 16-bit PCM WAVs stored in `Sources/Pokekute/Resources/`. `make app` copies them into `Pokekute.app/Contents/Resources/`. `PikachuSoundPlayer` loads them and plays through `NSSound` in separate reminder and click slots.

- The sound clips are bundled project assets supplied by the project owner (see [Credits and license](#credits-and-license)).
- If a clip is missing or unreadable, the app stays silent rather than crashing.
- System output volume, output device selection, and Do Not Disturb / Focus mute behaviour are controlled by macOS. Use **Test Pikachu Sound** to check the reminder clip quickly.
- The app never accesses the microphone; it only plays audio.

---

## Custom character guide

Pokekute supports three ways to add characters. The fastest is image import; for full control, author a `.pokechar` bundle.

### Option A — Add Character from Image…

Available in **Settings › Character** and the menu-bar **Character** submenu.

1. Choose a PNG, JPEG, HEIC, TIFF, or GIF image (EXIF orientation is applied). Transparent PNGs or images with a clean uniform background work best.
2. For a fully opaque image, Pokekute finds the most common colour around the border. If at least three corners match it, that plain background is flood-filled away. Images without a plain backdrop (corners disagree) and solid single-colour images are kept intact rather than erased.
3. The visible sprite is trimmed and fitted into a centred 44×44 box inside a 48×48 canvas. Larger sprites are area-averaged down; smaller sprites are scaled up with crisp nearest-neighbour pixels.
4. Colours are quantized deterministically to at most 31 opaque colours plus transparency. The character gets a two-frame `idle` bob (one pixel up/down) so a still image feels alive.
5. The result is saved as `<slug>.pokechar/character.json` in the Characters folder and selected immediately. The display name comes from the file name (`spark_fox.png` → `spark fox`). Existing bundles are never overwritten; importing the same name again creates `spark-fox-2`, `spark-fox-3`, and so on.
6. On failure (unreadable image, empty image, invalid output, unwritable folder), Settings shows an inline warning, an alert explains the problem, and no partial bundle is left behind.

**Limits of image import:** it creates a still sprite with a two-frame idle bob. It does not infer animation frames, walk cycles, or multi-pose sprites from a sheet, and it cannot remove a busy photo background automatically. A source larger than 2048 px per side is resized by ImageIO before conversion; the pure importer rejects dimensions above 2048 px.

### Option B — Drop in a `.pokechar` bundle

Character bundles live in:

```
~/Library/Application Support/Pokekute/Characters/
└── ember.pokechar/
    └── character.json
```

1. Use **Settings › Character › Reveal Characters Folder** to open the folder in Finder. The folder is created on demand for imports and reveal.
2. Create `<name>.pokechar/character.json` inside it.
3. Click **Reload Characters** (or relaunch). Valid characters appear in the Character picker and status menu. Invalid bundles are listed with specific diagnostics and never displace Pikachu or another valid character.

A complete runnable example is in [`Examples/Characters/ember.pokechar/character.json`](Examples/Characters/ember.pokechar/character.json). Ember is a 24×24 fire spirit that defines `idle`, `blink`, `tailWag`, `cheer`, `typing`, and `sleep`; the other clips fall back automatically. Copy that folder into your Characters folder and click **Reload Characters** to see Ember next to Pikachu.

### Option C — Author or tweak a bundle

`character.json` is a single JSON document. Full details and authoring tips are in [`docs/CHARACTERS.md`](docs/CHARACTERS.md). Here is the short version.

#### Top-level fields

| Field | Required | Notes |
| --- | --- | --- |
| `formatVersion` | Yes | Must be `1`. |
| `id` | Yes | 2–32 characters: lowercase letters, digits, and `-`; starts with a letter or digit; must not end with `-`. Must be unique. `pikachu` is reserved by the built-in character. |
| `name` | Yes | Display name; non-empty after trimming. |
| `author` | No | Free text. |
| `summary` | No | Free text. |
| `canvas` | Yes | `{ "width": W, "height": H }`, square (`W == H`), each 8–64 pixels. |
| `palette` | Yes | Map of single-character keys to colours. |
| `frames` | Yes | Map of frame names to arrays of row strings. |
| `animations` | Yes | Map of clip names to `{ "frames": [...], "frameDurationMs": [...] }`. `idle` is required. |

#### Palette and frames

- Palette keys are single non-space printable ASCII characters (codes 33–126). `.` is reserved for transparency and is always the background.
- Palette values are `#RRGGBB` or `#RRGGBBAA`.
- At most **32 colours** plus transparency. Colours are mapped deterministically by sorted key order.
- Frame names use 1–40 characters from `A–Z`, `a–z`, `0–9`, `-`, `_`.
- Each frame is an array of exactly `canvas.height` strings, each exactly `canvas.width` characters: `.` for transparent or a palette key.
- At most **96 frames** per character.
- Clip durations are in milliseconds, must match the number of frames, must be greater than `0` and at most `5000` ms, and no frame may repeat within one clip.
- `character.json` may be at most **512 KB**.

#### Clips and fallback chains

Only `idle` is required. Missing clips fall back automatically:

| Clip | Playback | Fallback when missing |
| --- | --- | --- |
| `idle` | Loop | — (required) |
| `blink` | One-shot (0.16 s) | `idle` |
| `ears` | One-shot (0.42 s) | `blink`, then `idle` |
| `wink` | One-shot (0.75 s) | `blink`, then `idle` |
| `tailWag` | One-shot (0.84 s) | `idle` |
| `cheer` | One-shot (0.90 s) | `idle` |
| `typing` | Loop | `tailWag`, then `idle` |
| `frenzy` | Loop | `typing`, then `tailWag`, then `idle` |
| `sleep` | Loop | `idle` |
| `walk` | Loop | `idle` |

One-shot clips fall back to the first frame of the listed clip for the clip's fixed duration. Looping clips use the fallback clip's frames and durations. For travel, design `walk` as a right-facing side-view run cycle: Pokekute mirrors it to run left and rotates it 90° on vertical stretches.

When custom clips are missing, Pikachu's built-in `walk`, `cheer`, `typing`, and other clips are replaced by the fallback chain above — so a minimal character with only `idle` still works everywhere, just without specialised travel or reaction art.

#### Minimal character

This 8×8 blob has one `idle` frame and is valid on its own. Save it as `blip.pokechar/character.json` in the Characters folder:

```json
{
  "formatVersion": 1,
  "id": "blip",
  "name": "Blip",
  "canvas": { "width": 8, "height": 8 },
  "palette": { "K": "#222222", "W": "#FFFFFF" },
  "frames": {
    "blip-0": [
      "........",
      "..KKKK..",
      ".KWWWWK.",
      ".KWKKWK.",
      ".KWKKWK.",
      ".KWWWWK.",
      "..KKKK..",
      "........"
    ]
  },
  "animations": {
    "idle": { "frames": ["blip-0"], "frameDurationMs": [500] }
  }
}
```

#### Sizes and canvas advice

Pokekute renders every character at 48 pt (small), 72 pt (medium, default), or 96 pt (large). Choose a square canvas that divides the target pixel counts evenly if you want uniform art pixels everywhere:

- **24×24** (Ember): divides 48, 72, and 96 evenly on 1× and 2× displays.
- **48×48** (Pikachu): even at small and large, and at medium on Retina (72 pt × 2 = 144 device px, 3 per art pixel).
- **16×16** and **32×32** work well on 2× Retina displays.
- Other square sizes still render with nearest-neighbour sampling, but some pixels will be a device pixel wider than their neighbours.

#### Validation and diagnostics

- The loader validates format version, `id`, square dimensions, palette keys and colours, frame rows, palette references, animation names, frame references, duplicate frames in a clip, and durations in deterministic sorted order, so a bundle with several problems always reports the same first error.
- Errors point at the offending frame, row, or animation, for example: `Frame "idle-0" row 3 has 23 characters; canvas width is 24.` or `Animation "idle" lists 1 durations for 2 frames.`
- A bundle must be a folder with `character.json`; a plain file or missing manifest is skipped with an explanation in Settings.
- Built-in `pikachu` is reserved; a custom bundle with `"id": "pikachu"` is rejected as a duplicate.
- Character files are treated as untrusted input: sizes are bounded before decoding, and nothing in a `character.json` can run code or read outside the Characters folder.

---

## Command line

The `Pokekute` executable is both the menu-bar app and a small non-UI CLI. With no arguments it launches the app; these modes run without starting the UI:

```text
Pokekute                                  Launch the menu-bar companion
Pokekute --export-preview <png>           Write a PNG contact sheet of every clip and frame
Pokekute --export-character-preview <bundle-or-json> <png>
                                          Write a contact sheet for any .pokechar character
Pokekute --export-iconset <dir>           Write an AppIcon.iconset folder (convert with iconutil)
Pokekute --version                        Print the version
Pokekute --help                           Show help
```

Examples:

```bash
swift run Pokekute --export-preview docs/preview.png
swift run Pokekute --export-character-preview Examples/Characters/ember.pokechar/character.json docs/ember-preview.png
swift run Pokekute --export-iconset build/AppIcon.iconset
.build/debug/Pokekute --version
```

`make preview` runs both preview exports. `scripts/build-app.sh` uses `--export-iconset` plus `iconutil` to generate the app icon.

---

## How it works

### Architecture at a glance

```mermaid
flowchart LR
    subgraph UserSpace["Your Mac"]
        Input["Keyboard / mouse"]
        Menu["Menu-bar menu & Settings"]
        Audio["Default audio output"]
    end

    subgraph Core["PokekuteCore — pure Swift"]
        Probe["ActivityDetector"]
        Brain["PetBrain"]
        Roam["RoamScheduler"]
        Travel["TravelPlan & ScenePlanner"]
        Timer["BreakTimer"]
        Chars["CharacterLibrary & JSON loader"]
        Render["PixelRenderer"]
    end

    subgraph Shell["Pokekute — AppKit / SwiftUI"]
        Model["AppModel"]
        Overlay["OverlayController / PetView"]
        Sound["PikachuSoundPlayer"]
        Status["StatusBarController"]
        Settings["SettingsView"]
    end

    Input -->|"CGEventSource idle ages"| Probe
    Probe --> Brain
    Menu --> Model
    Model --> Brain
    Model --> Roam
    Model --> Timer
    Model --> Travel
    Brain --> Render
    Travel --> Render
    Render --> Overlay
    Overlay -->|"clicks / drags"| Model
    Timer -->|"cheer + sound"| Model
    Model --> Sound --> Audio
    Model --> Status
    Model --> Settings
    Chars --> Model
```

### Repository layout

```text
.
├── .github/workflows/ci.yml      GitHub Actions: make test + make app on macOS
├── Package.swift                 SwiftPM package: PokekuteCore library, Pokekute app, two test targets
├── Makefile                      build, app, install, dist, test, preview, smoke, clean
├── README.md                     this file
├── CODING_STANDARDS.md           engineering rules used throughout the project
├── Examples/Characters/          runnable ember.pokechar sample
├── Sources/
│   ├── PokekuteCore/             pure behaviour, geometry, character format, rendering, activity parsing
│   └── Pokekute/                 AppKit/SwiftUI/ServiceManagement adapters, overlay, menu bar, settings UI, CLI
│       └── Resources/             bundled pikachu.wav and pika.wav
├── Tests/
│   ├── PokekuteCoreTests/        171 pure-core tests in 11 suites
│   └── PokekuteAppTests/         43 app-shell tests in 3 suites
├── docs/
│   ├── SPEC.md                   acceptance contract
│   ├── ARCHITECTURE.md           layers, seams, tick loop, testing notes
│   ├── CHARACTERS.md             full character authoring guide
│   ├── DESIGN.md                 original design ideation notes
│   ├── preview.png               built-in Pikachu contact sheet
│   └── ember-preview.png         example custom character preview
└── scripts/
    ├── build-app.sh              release build, icon, Info.plist, bundled sounds, ad-hoc signing
    ├── install.sh                install to /Applications or ~/Applications
    ├── package.sh                zip + DMG from a clean staged copy
    └── smoke-test.sh             launch, verify overlay window via CGWindowList, quit cleanly
```

### Design principles

- **Pure core, thin shell.** `PokekuteCore` imports only Foundation, CoreGraphics, ImageIO, and UniformTypeIdentifiers. It never imports AppKit, SwiftUI, or ServiceManagement; it never reads the clock or uses system randomness directly. Time arrives through `now: TimeInterval` parameters and random choices come from an injected `SeededRNG`. That is what lets the brain, roaming, travel, timers, geometry, and character format be tested without a UI or real timers.
- **Protocol seams at the edge.** `ActivityProbing`, `LoginItemControlling`, and `SoundPlaying` are small protocols implemented by AppKit/ServiceManagement adapters and by deterministic test fakes.
- **Deterministic art pipeline.** Built-in Pikachu is procedural text-defined pixel art generated by `PikachuArt`; custom characters are validated palette-indexed frames loaded from JSON bundles. Image import is deterministic quantization and resampling in pure core code.
- **Graceful degradation.** Unavailable activity probes, login-item failures, missing clips, unreadable sounds, invalid bundles, and disconnected displays all fail safely without crashing or losing settings.
- **Privacy by construction.** Activity is reduced to event ages; the only pointer reads are local to the pet view for click-through and dragging. There is no networking code.

### The 30 Hz tick

`AppModel.tick(at:)` runs thirty times per second:

1. Sample the activity probe and convert key/click ages into counts with `ActivityDetector` (or skip counts and reset when reactions are off).
2. Advance `BreakTimer` and refresh the published status; when the deadline is reached, queue a `cheer` with `PetBrain` and play the bundled `pikachu.wav` once.
3. Advance `PetBrain` to get the current clip and frame. Manual forced naps ignore activity; natural naps wake on activity; commands such as Wake Up, Cheer!, Wink, and break-reminder cheer are processed here.
4. Ask `RoamScheduler` whether it is time to move to the next perch; if so, start perimeter travel.
5. Advance an in-flight travel plan along the screen perimeter, showing the `walk` run cycle. `TravelPlan.orientation(at:)` mirrors leftward travel and turns a quarter turn on vertical stretches (down the right edge is the right-facing art rotated clockwise; down the left edge is the left-facing art rotated counterclockwise; upward turns mirror that logic).
6. Render the frame through `PixelRenderer` (cached per character, frame, and orientation) and hand geometry/image to `OverlayController`, showing the simulated pill only when appropriate.

`NSApplication.didChangeScreenParametersNotification` triggers `handleScreensChanged()`, which re-resolves the display, falls back to automatic selection when the chosen display disconnects, and re-plans placement. `NSWorkspace.didWakeNotification` resets activity detection and refreshes geometry.

Read more in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md). The acceptance contract is [`docs/SPEC.md`](docs/SPEC.md).

---

## Privacy and security

Pokekute does not ask for Accessibility, Input Monitoring, Screen Recording, microphone, or any other permission, and it does not make network requests.

- **Activity detection:** `SystemActivityProbe` samples `CGEventSource.secondsSinceLastEventType` for key-down and mouse-button-down events in the combined session state. The app compares only the *ages* of those events to notice new presses and clicks. It never inspects key codes, interpreted characters, cursor position history, window titles, or application names.
- **Pet interaction:** local mouse handling reads the pointer location transiently to decide whether the cursor is over the pet's opaque pixels and to compute drag offsets (and to decide whether a mouse-up counts as a click). Those coordinates are never stored, logged, or transmitted.
- **Audio:** the bundled `pikachu.wav` and `pika.wav` clips play through the default audio output. No microphone or other audio input is accessed.
- **Persistence:** settings are stored locally in `UserDefaults` under `com.pokekute.app`; custom characters are plain JSON files under `~/Library/Application Support/Pokekute/Characters/`.
- **Character files:** bundles are validated as untrusted input with strict size and shape bounds before decoding; nothing in a character file can execute code or read outside the Characters folder.
- **No network:** there is no networking code, no telemetry, no crash reporter, and no auto-update mechanism. `README.md` badges and activity widgets are rendered by GitHub/browser image services and are not part of the app.
- **If activity data is unavailable:** the app stays in idle/napping/roaming behaviour without crashing. Reactions can be disabled entirely in Settings; real activity still resets the nap timer so Pikachu does not fall asleep while you are actively typing.

---

## Build, test and package

### Requirements for building

- macOS 14 or later with Swift command line tools (Swift 5.9-compatible package; tested with Swift 6.3 Command Line Tools on macOS 26, arm64).
- No Xcode project and no third-party dependencies. Full Xcode is optional.

### Make targets

| Command | What it does |
| --- | --- |
| `make` or `make app` | Builds the release binary and assembles `dist/Pokekute.app` with icon, `Info.plist`, bundled WAVs, and ad-hoc signature. |
| `make build` | Runs a plain `swift build` (debug build of the core library and CLI/app executable). |
| `make install` | Builds the app, then installs it to `/Applications/Pokekute.app` (falling back to `~/Applications/Pokekute.app` when `/Applications` is not writable). Quits a running copy first. |
| `make dist` | Builds the app and packages `dist/Pokekute-1.0.0.zip` and `dist/Pokekute-1.0.0.dmg` from a clean staged copy outside the repository (so file-provider attributes do not leak into artifacts), then verifies the signature. |
| `make test` | Runs the full test suite (214 tests, 14 suites) with the right Swift Testing flags on Command Line Tools-only installs. |
| `make preview` | Regenerates `docs/preview.png` and `docs/ember-preview.png` from the CLI exporters. |
| `make smoke` | Builds the app and runs `scripts/smoke-test.sh dist/Pokekute.app`: launches it, confirms the pet overlay window appears via `CGWindowList`, asks it to quit, and checks that it exits. |
| `make clean` | Removes `.build`, `build`, and `dist`. |

### Tests

```bash
make test       # full suite; works with Command Line Tools only
swift test      # equivalent when full Xcode is installed
```

Current coverage (214 tests, 14 suites):

- **`PokekuteCoreTests` — 171 tests, 11 suites:** character and loader validation (including corrupt and malformed bundles), pixel rendering with mirroring and quarter-turn orientations, built-in run cycle, activity detection, brain transitions and determinism, manual-nap persistence against activity, placement and travel geometry and facing, display resolution and fallback, settings decoding with clamping, break-reminder timer and interval logic, character library loading, image-to-character conversion (background removal, scaling, palette quantization, id/name derivation, deterministic output, graceful fallbacks), and the shipped Ember example.
- **`PokekuteAppTests` — 43 tests, 3 suites:** `AppModel` with fake activity/login-item/sound adapters (startup fallback, live settings apply and persistence, break-reminder start/countdown/sound/cheer/reset, reminder waking a manual nap, forced nap ignoring menu-click activity until Wake Up, bundled `pikachu.wav`/`pika.wav` validity, click sound wiring, travel orientation, free dragging and clamping, roaming from a dropped spot, display fallback, reactions-off naps, character switching, image import with orientation checks and non-overwriting bundles, launch-at-login failures), `OverlayController` panel flags/geometry, opaque-pixel hit testing, click-through toggling, drag forwarding, mouse-up click callback, and status-menu structure/actions including Break Reminder start, countdown, stop, and Test Pikachu Sound.

Tests are written in XCTest style with `import Testing` and a small local `XCTestShim` of `XCTAssert*` helpers (one copy per test target). Apple Command Line Tools ship the Swift Testing framework but not the XCTest module, and SwiftPM does not add the CLT framework search paths for test targets on CLT-only installs. `make test` supplies those search paths when needed; full Xcode installs run plain `swift test`.

### Continuous integration

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs on `macos-latest` for pushes to `main`, pull requests, and manual dispatches:

1. `swift --version`
2. `make test`
3. `make app`
4. `codesign --verify --deep --strict dist/Pokekute.app`

The CI badge at the top reflects the latest run on `main`.

### Build notes

- `make app` runs `scripts/build-app.sh`: release build, icon export via `--export-iconset` + `iconutil`, `Info.plist` generation (`LSUIElement` true), copying bundled WAVs into `Contents/Resources`, ad-hoc signing with stray-extended-attribute retry for Documents/Desktop file-provider sync, and signature verification.
- `make dist` stages a clean copy in a temporary directory with `ditto --norsrc --noextattr --noacl --noqtn` before zipping and creating the DMG.
- `make smoke` requires a logged-in GUI session to verify the overlay window via `CGWindowList`; CI intentionally stops at building and verifying the app bundle.

---

## Troubleshooting and FAQ

<details>
<summary><strong>Pikachu does not appear in the menu bar or on screen</strong></summary>

- The app is an `LSUIElement` menu-bar app with no Dock icon. Look for the small Pikachu face in the menu bar; it may be hidden behind the notch or in a menu-bar overflow utility.
- Confirm the app is running: `pgrep -fl Pokekute` or `open -a Pokekute`.
- Check that **Hide Pokekute** was not chosen; use **Show Pokekute** from the menu.
- Multiple displays: check **Settings › Placement › Display**. Automatic prefers a built-in notched display, then main. A selected display that disconnects falls back to Automatic.
- If needed, read the built app's window list: `make smoke` runs a basic launch/overlay/quit check.

</details>

<details>
<summary><strong>Pikachu does not react when I type or click</strong></summary>

- Check **Settings › Behaviour › React to typing and clicks** is on.
- Reactions are based on public `CGEventSource` idle ages, not exact key events. If the system probe returns no usable values (or another tool blocks them), Pikachu degrades to idle/nap/roam behaviour.
- The frenzy threshold depends on **Sensitivity**: Relaxed needs 12 presses/s, Balanced 8, Energetic 5. Ordinary typing still shows the typing clip below the frenzy threshold.
- A manual **Take a Nap** ignores typing and clicks by design; choose **Wake Up** (or **Cheer!** / **Wink**).

</details>

<details>
<summary><strong>Why does clicking the menu-bar icon wake Pikachu, or why did it not?</strong></summary>

- A natural nap wakes on activity.
- A manual **Take a Nap** stays asleep through typing, clicks, and opening the menu-bar icon. Only **Wake Up**, **Cheer!**, **Wink**, or a finished break reminder wakes it. This is intentional: opening the menu to reach Wake Up should not wake it early.

</details>

<details>
<summary><strong>I cannot drag Pikachu / clicks pass through it</strong></summary>

- Pikachu is click-through on transparent pixels. Grab it on an opaque part of the sprite, not a transparent corner. The built-in Pikachu is mostly opaque across its body, ears, tail, and feet.
- Clicking without moving leaves it on its perch and plays `pika.wav`; drag beyond 4 pt to move it.
- A dragged pet is clamped to the display under its centre and can cross displays. Size, display, or screen-geometry changes snap it back to its planned perch.
- If the overlay is hidden, use **Show Pokekute**.

</details>

<details>
<summary><strong>I hear no sound or the wrong sound</strong></summary>

- Use **Break Reminder › Test Pikachu Sound** (or **Settings › Break Reminder › Test Pikachu Sound**). It plays the bundled `pikachu.wav`.
- Check system output volume, output device, and Focus / Do Not Disturb mute behaviour.
- A reminder plays `pikachu.wav` once when the timer reaches zero; clicking Pikachu without dragging plays `pika.wav`. Dragging is silent.
- Verify the installed app contains both clips: `ls /Applications/Pokekute.app/Contents/Resources/*.wav`. If you build from source, run `make app` again; `make app` copies them from SwiftPM's resource bundle.
- Custom sounds are not supported at runtime; replacing clips requires a rebuild.

</details>

<details>
<summary><strong>Break reminder did not fire or disappeared after restarting</strong></summary>

- The selected duration persists, but the active countdown is in memory only. Quitting Pokekute cancels it.
- Check **Settings › Break Reminder** for the live countdown, or open the **Break Reminder** submenu for `Next break in m:ss`.
- Hiding the pet still lets a running timer finish and play its sound; **Reset to Defaults** stops it.
- The timer does not change macOS Focus / Do Not Disturb; it is an in-app reminder.

</details>

<details>
<summary><strong>My custom character or image import is broken</strong></summary>

- Open **Settings › Character**. Invalid `.pokechar` bundles are listed with a specific diagnostic; Pikachu and other valid characters remain available.
- Check the folder is `Name.pokechar/character.json` inside `~/Library/Application Support/Pokekute/Characters/`, the canvas is square 8–64 px per side, there are at most 96 frames and 32 colours plus transparency, durations are 1–5000 ms, and `idle` exists.
- For image import: transparent PNGs or a clean uniform background give the best results. Busy photo backgrounds stay in the sprite. A solid single-colour image is kept intact rather than erased. Importing the same filename again creates `-2`, `-3`, … rather than overwriting.
- Image import produces a two-frame idle bob, not a multi-frame animation; hand-author `character.json` for walk, typing, sleep, and other clips.

</details>

<details>
<summary><strong>Launch at Login did not stick</strong></summary>

- Toggle **Launch at Login** in the status menu or Settings. Registration uses `SMAppService.mainApp`; if macOS rejects it or it does not take effect, Pokekute shows the reason and reverts the saved preference.
- Check **System Settings › General › Login Items** if the system requires approval.

</details>

<details>
<summary><strong>First launch is blocked by macOS</strong></summary>

Builds are ad-hoc signed, not Developer ID signed or notarized. Right-click the app and choose **Open**, or allow it in **System Settings › Privacy & Security › Open Anyway**. Builds created locally on your Mac launch normally.

</details>

<details>
<summary><strong>`swift test` fails on a Command Line Tools-only install</strong></summary>

Use `make test`. Swift Testing ships with Command Line Tools, but SwiftPM does not add its framework search paths for test targets on CLT-only installs; `make test` detects that setup and passes the flags. Full Xcode installs can use either `make test` or `swift test`.

</details>

<details>
<summary><strong>How do I reset everything?</strong></summary>

Use **Settings › General › Reset to Defaults** (restores preferences, stops a running reminder, resets Launch at Login to off), or delete the app, `~/Library/Application Support/Pokekute`, and the `com.pokekute.app` defaults domain as shown in [Uninstall](#uninstall).

</details>

---

## Roadmap and ideas (not yet implemented)

These are ideas for later; none are part of the current v1 build. They are listed here so the current feature set and possible next steps are clearly separated.

- Multiple pets at once or per display.
- A custom sound picker or per-reminder sound choices.
- Optional macOS Focus / Do Not Disturb integration for focus sessions.
- A visual character and animation editor, plus more bundled characters and community packs.
- Multi-frame animation extraction from sprite sheets during image import.
- Event-tap-based per-key paw animation (would require Input Monitoring permission).
- Developer ID signing, notarization, universal binary, and auto-updates.
- Menu-bar timer controls with a live countdown title or notifications.
- Themes, palettes, and additional UI customization.

---

## Project activity

<div align="center">

<img src="https://streak-stats.demolab.com?user=mcrao&theme=gruvbox&hide_border=true" height="165" alt="GitHub contribution streak for mcrao">

<img src="https://ghchart.rshah.org/FFCB05/mcrao" width="663" alt="GitHub contribution chart for mcrao">

<img src="https://github-profile-summary-cards.vercel.app/api/cards/profile-details?username=mcrao&theme=github_dark" width="95%" alt="GitHub profile summary for mcrao">

<img src="https://github-profile-summary-cards.vercel.app/api/cards/stats?username=mcrao&theme=github_dark" width="47%" alt="GitHub stats for mcrao">
<img src="https://github-profile-summary-cards.vercel.app/api/cards/most-commit-language?username=mcrao&theme=github_dark" width="47%" alt="Most-used commit languages for mcrao">

<a href="https://star-history.com/#mcrao/pokekute&Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=mcrao/pokekute&type=Date&theme=dark">
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=mcrao/pokekute&type=Date">
    <img alt="Star history for mcrao/pokekute" src="https://api.star-history.com/svg?repos=mcrao/pokekute&type=Date" width="600">
  </picture>
</a>

</div>

These widgets are external GitHub README services (Streak Stats, GitHub Chart, GitHub Profile Summary Cards, and Star History). The streak, contribution chart, and profile summary cards describe the maintainer's GitHub profile; the star history is specific to `mcrao/pokekute`. Repository-specific stars, forks, issues, last commit, and size are shown in the badges at the top. These widgets are not part of the app and do not run any code on your Mac.

---

## Contributing

Contributions, bug reports, and character bundles are welcome.

1. Read [`CODING_STANDARDS.md`](CODING_STANDARDS.md) and [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) before changing code.
2. Fork the repository and create a branch from `main`.
3. Keep `PokekuteCore` pure — no AppKit, SwiftUI, or ServiceManagement imports, no direct clock or randomness. Put OS adapters in `Sources/Pokekute/` behind small protocols.
4. Add or update tests for behaviour changes. Run `make test` and `make smoke` before opening a pull request.
5. Update `README.md`, `docs/SPEC.md`, or `docs/CHARACTERS.md` when behaviour, settings, or formats change.
6. For character bundles, include the `.pokechar` folder (or a preview) and make sure the full test suite still passes.

If you are reporting a bug, useful details include: macOS version, Mac model/display setup, steps to reproduce, whether it involves a built-in or custom character, whether a break reminder was running, and whether sounds are affected.

---

## Credits and license

- Inspired by [wayland-bongocat](https://github.com/saatvik333/wayland-bongocat) by saatvik333 and the wider Bongo Cat desktop-pet tradition.
- Built with Swift, AppKit, SwiftUI, CoreGraphics, ImageIO, UniformTypeIdentifiers, and ServiceManagement. No third-party packages.
- Built-in Pikachu pixel art is original procedural pixel art generated by this repository's code. The example Ember character is original art for this project.
- Bundled sound clips `pikachu.wav` (break reminder) and `pika.wav` (pet click) were supplied by the project owner; `README.md` embeds them only as part of the application bundle.
- Pokekute is an unofficial fan project and is not affiliated with or endorsed by Nintendo, Creatures, or GAME FREAK. Pokémon and Pikachu are trademarks of their respective owners.
- Released under the [MIT License](LICENSE) © 2026 Pokekute contributors.

<div align="center">

**Made with a tiny Pikachu, a lot of Swift, and no telemetry.**

<a href="https://github.com/mcrao/pokekute">GitHub</a> · <a href="https://github.com/mcrao/pokekute/issues">Issues</a> · <a href="https://github.com/mcrao/pokekute/blob/main/docs/CHARACTERS.md">Character guide</a> · <a href="https://github.com/mcrao/pokekute/blob/main/docs/ARCHITECTURE.md">Architecture</a>

</div>
