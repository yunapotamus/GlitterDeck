# Working on GlitterDeck

GlitterDeck is a Swift 6 macOS app for USB lighting controls. Keep SwiftUI in `GlitterDeckApp/` and device
code in `Packages/GlitterDeckKit/`. See the [development guide](docs/DEVELOPMENT.md) for commands,
protocol references, and the procedure for adding a device.

## Workflow

- Edit `project.yml` for project changes. Run `task generate` after adding, renaming, or deleting
  files under `GlitterDeckApp/`. XcodeGen generates the ignored `.xcodeproj` and the tracked
  `GlitterDeckApp/Info.plist`.
- Run `task format-check` and `task test` for Swift changes. Run `task build` for app changes.
- Keep shared HID and color code in `GlitterCore`. Keep device commands and model matching in
  `GloriousKit` or `SteelSeriesKit`. Both targets depend only on `GlitterCore`.
- Preserve unrelated device settings. Verify the exact model, report layout, and active profile
  before enabling writes for new hardware.
- Use protocol references for facts. Write the implementation independently.
- Update the supported devices in `README.md` when compatibility changes. Keep engineering details
  in `docs/DEVELOPMENT.md` and coding instructions here.

## Swift conventions

- Use SwiftFormat with `.swiftformat`, two-space indentation, and a 120-column limit.
  When arguments or parameters wrap, put each on its own line.
- Use Swift 6 strict concurrency and `@MainActor` for UI types.
- Use the `@Observable` macro for view models. Mark properties that should not trigger view
  updates with `@ObservationIgnored`. In views, use `@Bindable` for `$` bindings and a plain
  property otherwise. Read observable properties in `body` and pass values to helpers.
  Check that controls refresh after an asynchronous load or disconnect.
- Use `LocalizedStringKey` for user-facing text and `String` for internal strings.
- Name views with a `View` suffix. Containers and screen-level views may use `Panel` or `Screen`.
  End view model names with `ViewModel`. Match filenames to types and keep one type per file
  except for small related types.
- Give each feature its own folder under `GlitterDeckApp/` with its view model at the feature root.
- Use Swift Testing with `@Suite`, descriptive `@Test` names, `#expect`, `#require`, and `Issue.record`.
  Use `FakeKeyboardTransport` for the GMMK, `FakeMouseTransport` for the Model D, and
  `FakeApexKeyboardTransport` for the Apex 3 TKL. Keep all tests independent of real hardware.
- Use American English in identifiers, comments, test names, and commit messages. Preserve
  spelling in quoted API names.
- Describe the current behavior in comments. Put history in commit messages. Use `TODO:` and
  `FIXME:` for outstanding work. Back up guarantees in comments with tests.
