import GlitterCore
@testable import GloriousKit
import Synchronization
import Testing

private final class FakeMouseTransport: MouseTransport, Sendable {
  private let replies: Mutex<[[UInt8]]>
  private let sent = Mutex<[[UInt8]]>([])

  init(_ replies: [[UInt8]]) {
    self.replies = Mutex(replies)
  }

  var reports: [[UInt8]] { sent.withLock { $0 } }

  func setFeature(_ bytes: [UInt8]) {
    sent.withLock { $0.append(bytes) }
  }

  func getFeature(id: UInt8, length: Int) throws -> [UInt8] {
    let reply = try replies.withLock {
      guard !$0.isEmpty else { throw MouseError.io(-1) }
      return $0.removeFirst()
    }
    let command = reports.last?[1]
    #expect(id == (command == 2 ? 5 : 4))
    #expect(length == (id == 5 ? 6 : 520))
    return reply
  }
}

@Suite("Model D lighting")
struct MouseControllerTests {
  private let profile: [UInt8] = [5, 2, 2, 0, 0, 0]
  private let queries: [[UInt8]] = [[5, 2, 0, 0, 0, 0], [5, 0x21, 0, 0, 0, 0]]

  private var config: [UInt8] {
    var bytes = [UInt8](repeating: 0, count: 131)
    bytes[0] = 4
    bytes[1] = 0x21
    bytes[9] = 6
    bytes[10] = 4
    bytes[11] = 0x14
    bytes[0x35 ... 0x3D] = [1, 0x43, 1, 0x20, 10, 30, 20, 0x42, 7]
    bytes[0x81] = 2
    return bytes
  }

  @Test("read selects the active profile and loads each effect's parameters")
  func read() async throws {
    let transport = FakeMouseTransport([profile, config])
    var settings = try await MouseController(transport: transport).readLighting()
    #expect(transport.reports == queries)
    #expect(settings.profile == 2)
    #expect(settings.mode == .glorious)
    #expect(settings.brightness == 4)
    #expect(settings.speed == 3)
    #expect(settings.movesUp)
    settings.mode = .fixed
    #expect(settings.brightness == 2)
    #expect(settings[color: 0] == LightingColor(red: 10, green: 20, blue: 30))
    settings.mode = .glorious
    #expect(!settings.hasChanges)
  }

  @Test("saving reads again, preserves the new DPI and opaque bytes, and sends one RBG write", arguments: [131, 520])
  func save(length: Int) async throws {
    var fresh = config
    fresh += repeatElement(0xAA, count: length - fresh.count)
    fresh[11] = 0x34
    fresh[0x1D] = 0xFF
    fresh[0x82] = 0xBB
    var confirmed = fresh
    confirmed[0x35] = 2
    confirmed[0x38 ... 0x3B] = [0x30, 1, 3, 2]
    let transport = FakeMouseTransport([profile, config, profile, fresh, profile, confirmed])
    let controller = MouseController(transport: transport)
    var draft = try await controller.readLighting()
    try await controller.writeLighting(draft)
    #expect(transport.reports == queries)

    draft.mode = .fixed
    draft.brightness = 3
    draft[color: 0] = LightingColor(red: 1, green: 2, blue: 3)
    let saved = try await controller.writeLighting(draft)
    #expect(!saved.hasChanges)
    #expect(saved.mode == .fixed)
    var expected = confirmed
    expected += repeatElement(0, count: 520 - length)
    expected[3] = 0x7B
    #expect(transport.reports == queries + queries + [expected] + queries)
  }

  @Test("an unconfirmed change reports failure without a second write")
  func verification() async throws {
    let transport = FakeMouseTransport([profile, config, profile, config, profile, config])
    var draft = try MouseLightingSettings(report: config, profile: 2)
    draft.mode = .off
    await #expect(throws: MouseError.verificationFailed) {
      try await MouseController(transport: transport).writeLighting(draft)
    }
    #expect(transport.reports.count(where: { $0.first == 4 }) == 1)
  }

  @MainActor
  @Test("rapid slider edits commit the final value and retry a stale read without rewriting")
  func liveBrightness() async throws {
    var initial = config
    initial[0x35] = 4
    initial[0x53] = 0x43
    var confirmed = initial
    confirmed[0x53] = 0x23
    let transport = FakeMouseTransport([profile, initial, profile, initial, profile, confirmed])
    let editor = try MouseLightingEditor(
      settings: MouseLightingSettings(report: initial, profile: 2),
      controller: MouseController(transport: transport),
      onError: { Issue.record($0) }
    )
    #expect(editor.saveTask == nil)
    editor.settings.brightness = 1
    editor.settings.brightness = 3
    editor.settings.brightness = 2
    await editor.saveTask?.value
    #expect(editor.settings.brightness == 2)
    #expect(!editor.settings.hasChanges)
    #expect(transport.reports.filter { $0.first == 4 }.map { $0[0x53] } == [0x23])
  }

  @MainActor
  @Test("a mode change during a save can return to the starting mode")
  func liveMode() async throws {
    var fixed = config
    fixed[0x35] = 2
    let transport = FakeMouseTransport([profile, config, profile, fixed, profile, fixed, profile, config])
    let editor = try MouseLightingEditor(
      settings: MouseLightingSettings(report: config, profile: 2),
      controller: MouseController(transport: transport),
      onError: { Issue.record($0) }
    )
    editor.settings.mode = .fixed
    while transport.reports.count < 3, editor.saveTask != nil {
      await Task.yield()
    }
    editor.settings.mode = .glorious
    await editor.saveTask?.value
    #expect(editor.settings.mode == .glorious)
    #expect(!editor.settings.hasChanges)
    #expect(transport.reports.filter { $0.first == 4 }.map { $0[0x35] } == [2, 1])
  }

  @MainActor
  @Test("a failed save leaves existing bindings readable and stops later writes")
  func failedEditor() async throws {
    let transport = FakeMouseTransport([])
    var failure: MouseError?
    let editor = try MouseLightingEditor(
      settings: MouseLightingSettings(report: config, profile: 2),
      controller: MouseController(transport: transport),
      onError: { failure = $0 as? MouseError }
    )
    editor.settings.speed = 1
    await editor.saveTask?.value
    #expect(failure == .io(-1))
    #expect(editor.settings.speed == 1)
    editor.settings.speed = 2
    #expect(editor.saveTask == nil)
    #expect(transport.reports == [queries[0]])
  }

  @MainActor
  @Test("disconnect discards pending edits and ignores stale controls")
  func disconnect() async throws {
    let transport = FakeMouseTransport([])
    let editor = try MouseLightingEditor(
      settings: MouseLightingSettings(report: config, profile: 2),
      controller: MouseController(transport: transport),
      onError: { Issue.record($0) }
    )
    editor.settings.mode = .fixed
    editor.settings.brightness = 1
    editor.invalidate()
    editor.settings.mode = .fixed
    await editor.saveTask?.value
    #expect(transport.reports.isEmpty)
  }

  @Test("only Fixed, Tail, Rave and Wave have four brightness levels")
  func brightness() throws {
    let offsets: [MouseLightingMode: Int] = [.fixed: 0x38, .tail: 0x53, .rave: 0x74, .wave: 0x7C]
    #expect(MouseLightingSettings.brightnessRange == 1 ... 4)
    for mode in MouseLightingMode.allCases {
      var draft = try MouseLightingSettings(report: config, profile: 2)
      draft.mode = mode
      #expect(mode.supportsBrightness == (offsets[mode] != nil))
      guard let offset = offsets[mode] else {
        let original = draft
        draft.brightness = 2
        #expect(draft == original)
        continue
      }
      for level in 0 ... 5 {
        draft.brightness = level
        let expected = min(max(level, 1), 4)
        #expect(draft.brightness == expected)
        #expect(try draft.writeReport(updating: config)[offset] == UInt8(expected << 4))
      }
    }
  }

  @Test("animated modes offer three speeds and preserve the brightness nibble")
  func speeds() throws {
    let offsets: [MouseLightingMode: Int] = [
      .glorious: 0x36, .multicolorBreathing: 0x3C, .tail: 0x53,
      .spectrum: 0x54, .rave: 0x74, .wave: 0x7C, .breathing: 0x7D,
    ]
    for mode in MouseLightingMode.allCases {
      var report = config
      report[0x35] = mode.rawValue
      #expect(mode.supportsSpeed == (offsets[mode] != nil))
      guard let offset = offsets[mode] else {
        var draft = try MouseLightingSettings(report: report, profile: 2)
        draft.speed = 2
        #expect(!draft.hasChanges)
        continue
      }
      report[offset] = 0x40
      var draft = try MouseLightingSettings(report: report, profile: 2)
      #expect(draft.speed == 3)
      #expect(!draft.hasChanges)
      for speed in 0 ... 4 {
        draft.speed = speed
        let expected = min(max(speed, 1), 3)
        #expect(draft.speed == expected)
        #expect(try draft.writeReport(updating: report)[offset] == 0x40 | UInt8(expected))
      }
    }
  }

  @Test("multicolor effects keep separate palettes and direction")
  func palettes() throws {
    var draft = try MouseLightingSettings(report: config, profile: 2)
    draft.movesUp = false
    let color = LightingColor(red: 8, green: 9, blue: 10)
    draft.mode = .multicolorBreathing
    #expect(draft.colorCount == 7)
    draft[color: 6] = color
    draft.mode = .rave
    #expect(draft.colorCount == 2)
    draft[color: 1] = color
    draft.mode = .breathing
    draft[color: 0] = color
    let bytes = try draft.writeReport(updating: config)
    #expect(bytes[0x37] == 0)
    #expect(bytes[0x50 ... 0x52] == [8, 10, 9])
    #expect(bytes[0x78 ... 0x7A] == [8, 10, 9])
    #expect(bytes[0x7E ... 0x80] == [8, 10, 9])
  }

  @Test("off only changes the effect ID and write header")
  func off() throws {
    var draft = try MouseLightingSettings(report: config, profile: 2)
    draft.mode = .off
    draft.brightness = 0
    var expected = config
    expected[3] = 0x7B
    expected[0x35] = 0
    #expect(try draft.writeReport(updating: config).prefix(131) == expected[...])
  }

  @Test("invalid profiles never select a configuration")
  func invalidProfile() async {
    let replies: [[UInt8]] = [[], [5, 2, 0, 0, 0, 0], [5, 2, 4, 0, 0, 0], [5, 1, 1, 0, 0, 0]]
    for reply in replies {
      let transport = FakeMouseTransport([reply])
      await #expect(throws: MouseError.unexpectedReply) {
        try await MouseController(transport: transport).readLighting()
      }
      #expect(transport.reports == [queries[0]])
    }
  }

  @Test("stale drafts, malformed configurations and failed reads never commit")
  func failedWrites() async throws {
    var draft = try MouseLightingSettings(report: config, profile: 2)
    draft.mode = .off
    let otherProfile: [UInt8] = [5, 2, 3, 0, 0, 0]
    var changed = config
    changed[0x35] = 2
    var invalidReplies = [[otherProfile], [profile, changed], [profile], [profile, Array(config.dropLast())]]
    for offset in [0, 1, 9, 0x35] {
      var invalid = config
      invalid[offset] = 0xFF
      invalidReplies.append([profile, invalid])
    }
    for replies in invalidReplies {
      let transport = FakeMouseTransport(replies)
      await #expect(throws: MouseError.self) {
        try await MouseController(transport: transport).writeLighting(draft)
      }
      #expect(!transport.reports.contains { $0.first == 4 })
    }
  }
}
