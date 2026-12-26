# Coding Standards

These rules apply to every change in this repository. The later code review checks against this file and `docs/SPEC.md`.

## Architecture
- `PokekuteCore` is the pure core: behaviour, geometry, character loading, rendering, activity parsing, and settings validation live here. It must not import AppKit, SwiftUI, or ServiceManagement.
- AppKit/SwiftUI/SMAppService code lives in `Pokekute` and stays thin: adapters, persistence glue, window presentation, and wiring. Business rules belong in the core.
- Put OS-facing dependencies behind a protocol seam (for example `ActivityProbing`, `KeyValueStore`, `LoginItemControlling`) only when there is a real second adapter (a test fake or a scripted variant). Do not add speculative abstractions.
- A public interface must be small and purposeful: callers should not need to know internal steps or state. Keep implementation details `internal`/`private`.

## Determinism and testability
- Core code takes time as a parameter (`now: TimeInterval`); never call `Date()`, `DispatchTime`, or timers in the core.
- Randomness in the core comes from the injected `SeededRNG`; never call `Int.random`, `Double.random`, or `SystemRandomNumberGenerator` directly.
- Every state transition, geometry rule, validation rule, and parser edge case gets a unit test. Tests use fixed clocks and fixed seeds, never sleeps or wall-clock tolerances.
- Prefer value types (`struct`, `enum`) in the core. Use classes only where identity is required (adapters, controllers, SwiftUI models).
- Favour pure functions that return results over functions that mutate shared state.

## Privacy and safety
- Never read, store, log, or transmit key codes, characters, or pointer coordinates. Activity handling compares event-age timestamps only.
- Custom character files are untrusted input: bound dimensions, palette size, frame count, and file size; never force-unwrap decoded data.
- Avoid force unwraps (`!`) and `try!` outside tests and compile-time constants. Use guards and descriptive errors.
- Do not use private Apple APIs. Do not request permissions that v1 does not need.

## Swift style
- Follow the Swift API Design Guidelines: clarity at the call site, names that describe roles, boolean properties read as assertions (`isSleeping`, `hasNotch`).
- One primary type per file, named after that type. File names match type names.
- Use `let` by default. Keep functions short enough to read in one screen; split helpers when a function mixes policy and mechanics.
- Use 4-space indentation. Avoid trailing whitespace. Keep lines under ~120 characters where practical.
- Doc comments (`///`) on public types and non-obvious public methods; comments explain *why*, not *what*. Do not leave commented-out code or TODOs.
- Errors are typed and conform to `LocalizedError` with messages that tell the user how to fix the input.
- UI strings are plain English for now; no localization framework in v1.

## Testing
- Use XCTest. Test names state the behaviour: `testFrenzyRequiresSustainedBurst()`.
- Test through public interfaces, not private helpers. One behaviour per test; use small helper builders to keep arrangement readable.
- No network, no real timers, no writes outside temporary directories in tests.
- Bug fixes come with a regression test.

## Dependencies and tooling
- No third-party runtime dependencies; use the macOS SDK only.
- The project builds with Swift Package Manager and Apple Command Line Tools; do not require an `.xcodeproj`.
- `swift build`, `swift test`, and `make app` must stay green.
