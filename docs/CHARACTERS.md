# Creating custom characters

Pokekute v1 ships with Pikachu, and it also loads your own characters from

```
~/Library/Application Support/Pokekute/Characters/
```

Each character is a folder named `<something>.pokechar` containing a single `character.json` file:

```
~/Library/Application Support/Pokekute/Characters/
└── ember.pokechar/
    └── character.json
```

Use **Settings › Character › Reveal Characters Folder** to open the folder in Finder, drop your bundle in, then click **Reload Characters** (or relaunch the app). Valid characters appear in the Character picker in Settings and in the status menu. Invalid bundles are listed with a specific diagnostic and never displace Pikachu or another valid character.

A complete, runnable example lives in [`Examples/Characters/ember.pokechar/character.json`](../Examples/Characters/ember.pokechar/character.json). Ember is a 24×24 fire spirit that defines `idle`, `blink`, `tailWag`, `cheer`, `typing`, and `sleep` — the other clips fall back automatically.

![Ember, the example character](ember-preview.png)

## Format at a glance

`character.json` is a single JSON document with these top-level fields:

| Field | Required | Notes |
| --- | --- | --- |
| `formatVersion` | yes | Must be `1`. |
| `id` | yes | 2–32 characters, lowercase letters, digits, and `-`; starts with a letter or digit, must not end with `-`. Must be unique; `pikachu` is reserved. |
| `name` | yes | Display name, non-empty. |
| `author` | no | Free text. |
| `summary` | no | Free text. |
| `canvas` | yes | `{ "width": W, "height": H }`, square (`W == H`), each 8–64 pixels. |
| `palette` | yes | Map of single-character keys to colours. See below. |
| `frames` | yes | Map of frame names to arrays of row strings. |
| `animations` | yes | Map of clip names to `{ "frames": [...], "frameDurationMs": [...] }`. `idle` is required. |

### Palette

- Keys are single non-space printable ASCII characters (codes 33–126). `.` is reserved for transparency and is always the background.
- Values are colours as `#RRGGBB` or `#RRGGBBAA`.
- At most **32 colours** (plus transparency).
- The order of keys in the file does not matter; colours are mapped deterministically by sorted key.

### Frames

- Frame names use 1–40 characters from `A–Z`, `a–z`, `0–9`, `-`, `_`.
- Each frame is an array of exactly `canvas.height` strings.
- Each row is exactly `canvas.width` characters: either `.` (transparent) or a key from `palette`.
- A character may have at most **96 frames**.

### Animations

A clip lists frame names and one duration in milliseconds per entry:

```json
"idle": { "frames": ["idle-0", "idle-1"], "frameDurationMs": [560, 440] }
```

- Clip names must be one of the ten below; unknown names are rejected.
- `frames` must be non-empty, with no repeated frame name inside one clip.
- `frameDurationMs` must have the same length as `frames`. Every duration must be greater than `0` and at most `5000` ms.
- Only `idle` is required.

| Clip | Playback | Fallback when missing |
| --- | --- | --- |
| `idle` | loop | — (required) |
| `blink` | one-shot (0.16 s) | `idle` |
| `ears` | one-shot (0.42 s) | `blink`, then `idle` |
| `wink` | one-shot (0.75 s) | `blink`, then `idle` |
| `tailWag` | one-shot (0.84 s) | `idle` |
| `cheer` | one-shot (0.90 s) | `idle` |
| `typing` | loop | `tailWag`, then `idle` |
| `frenzy` | loop | `typing`, then `tailWag`, then `idle` |
| `sleep` | loop | `idle` |
| `walk` | loop | `idle` |

One-shot clips fall back to the first frame of the listed clip for the clip's fixed duration. Looping clips use the fallback clip's frames and durations. `idle` is what you see during normal sitting, so make it charming.

## Minimal character

This 8×8 blob has a single `idle` frame and is valid on its own. Save it as `blip.pokechar/character.json` inside the Characters folder:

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

Pokekute renders it at 48, 96, or 144 pt using nearest-neighbour scaling. Choose a canvas whose side divides the target pixel counts evenly if you want perfectly even pixel widths everywhere: 48×48 (what Pikachu uses) or 24×24 (Ember) work at every size on 1× and 2× displays; 16×16 and 32×32 also work on 2× Retina displays. Other square sizes still render with nearest-neighbour sampling, but some pixels will be a device pixel wider than their neighbours. Everything else (blinking, typing, sleep, walking) reuses the idle frame until you add more clips.

## Limits and validation

- `character.json` may be at most **512 KB**.
- Canvas must be square, 8–64 px per side. At most 96 frames. At most 32 colours. Durations: `(0, 5000]` ms.
- The loader validates the format version, id, square dimensions, palette keys and colours, frame rows, palette references, animation names, frame references, duplicate frames in a clip, and durations. Animations are checked in sorted name order, so a bundle with several problems always reports the same first error.
- Error messages point at the offending frame, row, or animation, for example:
  `Frame "idle-0" row 3 has 23 characters; canvas width is 24.` or `Animation "idle" lists 1 durations for 2 frames.`
- If a bundle is a plain file rather than a folder, or has no `character.json`, it is skipped with an explanation in **Settings › Character**.
- The built-in `pikachu` id is reserved; a custom bundle with `"id": "pikachu"` is rejected as a duplicate.

## Authoring tips

1. Start from the minimal character above, or copy `Examples/Characters/ember.pokechar` and change the `id`, `name`, palette, and frames.
2. Keep the silhouette readable at 48 pt — a 48×48 canvas gives the most detail; 16×16 to 32×32 works well for simpler pets.
3. Use transparent padding around the character so motion frames (hops, ear twitches, wagging tails) have room inside the canvas.
4. Add `blink` first if you want a little life without extra work. `typing`, `frenzy`, and `walk` matter most for reactions.
5. Click **Reload Characters** in Settings after every edit; errors update immediately.

## Privacy

Character files are treated as untrusted input: sizes are bounded before decoding, and nothing in a `character.json` can run code or read outside the Characters folder.
