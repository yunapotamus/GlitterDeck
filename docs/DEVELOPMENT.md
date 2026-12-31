# Developing GlitterDeck

For installation and a quick build from source, see the [README](../README.md).
For the project's Swift conventions, see [AGENTS.md](../AGENTS.md).

## Commands

The build uses XcodeGen and [Task](https://taskfile.dev). Install SwiftFormat and Lefthook
with `brew install swiftformat lefthook` for formatting and Git hooks. Run `task --list` for all tasks.

```bash
task generate        # Regenerate GlitterDeck.xcodeproj from project.yml (the project is gitignored)
task build           # Generate + xcodebuild into build/
task run             # Build, then open build/Build/Products/Debug/GlitterDeck.app
task release VERSION=1.1.0  # Test and package a local DMG for Apple silicon and Intel
task test            # GlitterDeckKit package tests (swift test) run without hardware
task test -- --filter KeyboardConfigPacketTests            # One suite
task test -- --filter "KeyboardControllerTests/writeSequence"   # One test
task format          # SwiftFormat everything
task format-check    # Lint only
task hooks-install   # Install the pre-commit SwiftFormat hook
```

Edit `project.yml` to change project settings. Run `task generate` after adding, renaming, or deleting
a file under `GlitterDeckApp/` to refresh the generated Xcode project.

## Packaging a release

`task release` defaults to version `1.1.0`. Pass `VERSION=1.2.3` to set the app and disk image
version. The task runs the tests, builds the Release configuration, and signs the staged app
ad hoc, even if you use a development certificate for local builds. The DMG includes the app
with its license and a shortcut to Applications.

The files for a GitHub release are `build/release/GlitterDeck-1.1.0.dmg` and the matching
`.dmg.sha256` checksum. Packaging stays local. To verify a download, put both files in the
same directory and run `shasum -a 256 -c GlitterDeck-1.1.0.dmg.sha256` there.

Ad-hoc builds are unnotarized. macOS may block the first launch of a downloaded copy and
may require a new Input Monitoring grant after an update.

## Architecture

- `Packages/GlitterDeckKit` — device protocols and transports. No UI.
  - `Protocol/` contains value types. `KeyboardConfigPacket` builds the 64-byte keyboard reports.
    `KeyboardLightingSettings` encodes and decodes the eight-byte lighting block.
  - In `Transport/`, `KeyboardTransport` defines one method, `exchange(packet) -> reply`.
    `HIDKeyboardTransport` implements it with IOKit. Tests use `FakeKeyboardTransport`.
  - `KeyboardController` — turns intent (read active profile, read/write lighting) into packet sequences.
  - `HIDMouseMonitor` watches for the mouse. Each attachment gets a `MouseController` actor that
    serializes feature transfers through `MouseTransport`. Tests use `FakeMouseTransport`.
- `GlitterDeckApp` — the SwiftUI app. `KeyboardLightingViewModel` owns the transport and controller, loads the active
  profile's settings on connect, and writes every edit back, collapsing edits made while a write is in
  flight into a single follow-up write. The Mouse panel opens automatically when the mouse is present
  at launch. `MouseLightingViewModel` creates a `MouseLightingEditor` for each connection. The controls
  bind to that editor's nonoptional settings. Mode, direction and speed changes save immediately.
  Brightness and color edits wait for a 120 ms pause to limit writes during a drag.

### Keyboard protocol

The SONiX GMMK matches USB `0c45:652f` and can appear as "USB DEVICE".

The keyboard exposes two HID interfaces. Configuration uses the second one's vendor collection (usage page
`0xFF1C`, usage `0x92`, report ID 4, 64-byte reports in both directions). Every packet sent gets a 64-byte
reply, which the transport waits for before returning.

| Bytes in `KeyboardConfigPacket` | Contents |
| --- | --- |
| 0 | Report ID `0x04` |
| 1–2 | Little-endian sum of bytes 3–63 |
| 3 | Command |
| 4 | Length |
| 5–6 | Little-endian offset |
| 7 | Zero |
| 8–63 | Payload |

Command `0x03` reads the profile state. Payload byte 10 holds the zero-based active profile.
Use `0x05` to read lighting. To save changes, send begin (`0x01`), write lighting (`0x06`), then
end (`0x02`) to commit.

Each of the three profiles has a lighting block at offset `profile × 0x2A`. Its first eight bytes are mode,
brightness (0–9), speed (1 fastest to 4 slowest), direction (`0x00` right/down, `0xFF` left/up),
rainbow flag, R, G, B. Per-key colors for `custom` mode are a separate command (`0x11`) that is not
implemented.

The [rgb_keyboard](https://github.com/dokutan/rgb_keyboard) project (GPL-3.0) documents the
keyboard commands and per-key LED addresses.

### Wired Model D protocol

The SinoWealth wired Model D matches USB `258a:0033` and can appear as "Wired Gaming Mouse".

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

- Command-line probes can fail if the terminal lacks Input Monitoring. Launch the app with
  `open` (`task run`) so the grant attaches to the app itself.
- The grant is tied to the code signature. Builds are ad-hoc signed by default, so a rebuild can invalidate
  the grant. `Config/Base.xcconfig` explains how to set a stable signing identity in the gitignored
  `Config/Local.xcconfig`.
- App Sandbox is disabled. A sandboxed build would need additional entitlements for device access.

## Adding a device

The USB IDs identify candidates. The lighting protocol determines how much code they can share.
Start with the exact model, hardware revision, firmware version if available, and connection type.
A wired device and its wireless receiver can expose different interfaces.

1. **Identify the configuration interface.** Use `hidutil list` to find the vendor and product IDs.
   Inspect the HID usage pairs, report types, IDs, and sizes. Compare them with
   [HIDKeyboardTransport](../Packages/GlitterDeckKit/Sources/GlitterDeckKit/Transport/HIDKeyboardTransport.swift)
   or [HIDMouseMonitor](../Packages/GlitterDeckKit/Sources/GlitterDeckKit/Transport/HIDMouseMonitor.swift).
2. **Verify reads first.** Check a documented profile query and compare the results with known
   device settings. Confirm offsets, color order, supported effects, and brightness and speed ranges.
   Matching USB report sizes alone do not establish that writes are compatible.
3. **Choose the smallest implementation that fits.** A compatible revision can share a controller
   with explicit model matching and capability data. A different packet format needs its own encoder,
   decoder, and transaction tests. Keep the SwiftUI controls tied to supported capabilities.
4. **Test with simulated reports.** Cover invalid responses, disconnection, profile changes, and
   preservation of unrelated bytes. The Model D writes an entire profile, including DPI settings.
   Never send a speculative profile write to an unknown model.
5. **Verify on the target hardware.** Record the initial settings, change one lighting value,
   read it back, check the LEDs and unrelated settings, and restore the original value. Check
   reconnect behavior before listing the exact device and USB IDs in the README.
