# Glorious

A personal macOS app (Swift 6 / SwiftUI) that controls RGB lighting on a Glorious GMMK keyboard
(SONiX, USB `0c45:652f`, "USB DEVICE") and a wired Glorious Model D mouse
(SinoWealth, USB `258a:0033`, "Wired Gaming Mouse"). The app only edits lighting.

## Commands

Tooling: XcodeGen, SwiftFormat, Lefthook, and [Task](https://taskfile.dev) (`task --list`).

```bash
task generate        # Regenerate Glorious.xcodeproj from project.yml (the project is gitignored)
task build           # Generate + xcodebuild into build/
task run             # Build, then open build/Build/Products/Debug/Glorious.app
task release VERSION=1.0.0  # Test and package a local DMG for Apple silicon and Intel
task test            # GloriousKit package tests (swift test) run without hardware
task test -- --filter ConfigPacketTests            # One suite
task test -- --filter "KeyboardControllerTests/writeSequence"   # One test
task format          # SwiftFormat everything
task format-check    # Lint only
task hooks-install   # Install the pre-commit SwiftFormat hook
```

After adding, renaming, or deleting a file under `GloriousApp/`, run `task generate` — the Xcode project is
generated, so edit `project.yml`, never the `.xcodeproj`.

## Packaging a release

`task release` defaults to version `1.0.0`. Pass `VERSION=1.2.3` to set the app and disk image
version. The task runs the tests, builds the Release configuration, and signs the staged app
ad hoc, even if you use a development certificate for local builds. The DMG includes the app
with its license and a shortcut to Applications.

The files for a GitHub release are `build/release/Glorious-1.0.0.dmg` and the matching
`.dmg.sha256` checksum. Packaging stays local. To verify a download, put both files in the
same directory and run `shasum -a 256 -c Glorious-1.0.0.dmg.sha256` there.

Ad-hoc builds are unnotarized. macOS may block the first launch of a downloaded copy and
may require a new Input Monitoring grant after an update.

## Architecture

- `Packages/GloriousKit` — device protocols and transports. No UI.
  - `Protocol/` — pure value types. `ConfigPacket` builds the 64-byte reports; `LightingSettings` encodes
    and decodes the eight-byte lighting block. This is where the unit tests concentrate.
  - `Transport/` — `KeyboardTransport` is the seam: one method, `exchange(packet) -> reply`.
    `HIDKeyboardTransport` implements it with IOKit; tests use `FakeTransport`.
  - `KeyboardController` — turns intent (read active profile, read/write lighting) into packet sequences.
  - `HIDMouseMonitor` watches for the mouse. Each attachment gets a `MouseController` actor that
    serializes feature transfers through `MouseTransport`. Tests use `FakeMouseTransport`.
- `GloriousApp` — the SwiftUI app. `LightingViewModel` owns the transport and controller, loads the active
  profile's settings on connect, and writes every edit back, collapsing edits made while a write is in
  flight into a single follow-up write. The Mouse panel opens automatically when the mouse is present
  at launch. `MouseLightingViewModel` creates a `MouseLightingEditor` for each connection. The controls
  bind to that editor's nonoptional settings. Mode, direction and speed changes save immediately.
  Brightness and color edits wait for a 120 ms pause to limit writes during a drag.

### Keyboard protocol

The keyboard exposes two HID interfaces. Configuration uses the second one's vendor collection (usage page
`0xFF1C`, usage `0x92`, report ID 4, 64-byte reports in both directions). Every packet sent gets a 64-byte
reply, which the transport waits for before returning.

Packet layout (`ConfigPacket`): `[0]` report ID `0x04`, `[1–2]` little-endian sum of bytes 3–63, `[3]`
command, `[4]` length, `[5–6]` little-endian offset, `[7]` zero, `[8…]` payload.

Commands in use: `0x01` begin, `0x02` end (commits), `0x03` read profile state (payload byte 10 = active
profile, 0-based), `0x05` read lighting, `0x06` write lighting. Writes go between begin and end.

Each of the three profiles has a lighting block at offset `profile × 0x2A`. Its first eight bytes are mode,
brightness (0–9), speed (a delay: 1 fastest – 4 slowest), direction (`0x00` right/down, `0xFF` left/up),
rainbow flag, R, G, B. Per-key colors for `custom` mode are a separate command (`0x11`) that is not
implemented.

The protocol facts come from the open-source [rgb_keyboard](https://github.com/dokutan/rgb_keyboard) project
(GPL-3; consult it for facts, do not copy code from it). It lists the remaining commands and the per-key
LED addresses.

### Wired Model D protocol

The mouse exposes its configuration collection on usage page `0xFF00`, usage 1. Use feature reports
on this interface. The pointer interface has no configuration reports.

1. Set then get report 5 with command `0x02` to read the active profile (1–3) at byte 2.
2. Set report 5 with command `0x11`, `0x21` or `0x31` for that profile, then get report 4.
   The Model D configuration uses 131 bytes including the report ID. The descriptor allows 520 bytes.
3. `MouseLightingSettings` keeps the lighting bytes at `0x35…0x80`. Each effect has separate
   parameters, with brightness in the high nibble and speed in the low nibble. Colors use R, B, G order.
4. Each save reads the profile again, checks for conflicting lighting changes, and merges the draft into
   the fresh report to preserve DPI and other settings. It sets byte 3 to `0x7B` (131 minus the
   eight-byte header), sends one 520-byte report 4 and reads back the lighting for verification.
   If the first read fails or still shows the old settings, only the read is retried.

The [Model D Wired guide](https://www.gloriousgaming.com/pages/guide-model-d-wired) lists four brightness
levels (1–4) for Fixed, Tail, Rave and Wave. All animated effects have three speeds (1–3). A stored
speed of zero plays as Fast. Use Fixed for steady light and Off to turn the LEDs off.

Protocol references include the [libratbag Model D entry](https://github.com/libratbag/libratbag/blob/master/data/devices/glorious-model-d.device),
its [SinoWealth driver](https://github.com/libratbag/libratbag/blob/master/src/driver-sinowealth.c)
and [gloriousctl](https://github.com/enkore/gloriousctl/blob/latest/gloriousctl.c).

### Input Monitoring

Both devices share their configuration interface with a keyboard collection, so macOS refuses to open it
(`kIOReturnNotPermitted`, `0xE00002E2`) until the process has the Input Monitoring permission.

- A process started from a terminal inherits the *terminal's* permission, so ad-hoc probes and scripts fail
  unless the terminal has been granted it. Launch the app with `open` (`task run`) so the grant attaches to
  the app itself.
- The grant is tied to the code signature. Builds are ad-hoc signed by default, so each rebuild invalidates
  the grant. `Config/Base.xcconfig` explains how to set a stable signing identity in the gitignored
  `Config/Local.xcconfig`.
- The app is not sandboxed; a sandboxed build would not be able to reach the device without extra
  entitlements.

## Coding standards

Adopted from the story-builder repo's Swift conventions.

- **Formatting**: 2-space indentation, 120-column limit, SwiftFormat with `.swiftformat`.
- **Argument wrapping**: when arguments or parameters wrap, each goes on its own line (SwiftFormat's
  `before-first` does not enforce this). Everything on one line is fine if it fits.
- **Concurrency**: Swift 6 strict concurrency. `@MainActor` for all UI-related types.
- **Observation**: `@Observable` view models, not `ObservableObject`/`@Published`. `@ObservationIgnored` for
  properties that should not trigger view updates. In views, `@Bindable` when `$` bindings are needed, plain
  `var` otherwise. Note `@Observable` is the macro; conforming to the `Observable` protocol alone does
  nothing.
- **Read `@Observable` properties directly in `body`** and pass the values to helpers. A read that happens
  only inside a `@ViewBuilder` computed property does not establish tracking and the view will not
  re-render.
- **UI strings**: `LocalizedStringKey` for user-facing text; `String` only for internal strings.
- **Naming**: view structs end in `View` (`Panel`/`Screen` allowed for containers and screen-level views);
  view models end in `ViewModel`; file names match the type. One type per file, except small related types.
- **Features**: a feature lives in its own folder under `GloriousApp/` (`Lighting/`), view model at the
  feature root.
- **Testing**: Swift Testing (`import Testing`, `@Suite`, `@Test("description")`, `#expect`, `#require`,
  `Issue.record`), not XCTest. Tests run against `FakeTransport`; nothing in the test suite may talk to
  real hardware.
- **Spelling**: American English in identifiers, comments, test names, and commit messages (`color`,
  `behavior`, `initialize`). Quoted API names keep their own spelling.
- **Comments describe the current state** of the code — what a thing is and does now. No history
  (*formerly*, *legacy*, *used to*, *replaces X*); that belongs in commit messages. `TODO:`/`FIXME:` are
  fine.
- **A comment that names a guarantee is a claim to be tested**: either a test exercises it or the comment
  is rewritten to describe what the code does today.
