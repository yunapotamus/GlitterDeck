import Foundation
import GlitterCore
@testable import SteelSeriesKit
import Testing

@MainActor
private final class FakeApexKeyboardTransport: ApexKeyboardTransport {
  var isConnected = true {
    didSet { onConnectionChange?(isConnected) }
  }

  var onConnectionChange: ((Bool) -> Void)?
  var reply: [UInt8] = [0xA3, 12] + Array(repeating: 0, count: 62)
  var sent: [[UInt8]] = []
  var fail = false

  func reopen() {}
  func send(_ bytes: [UInt8]) throws {
    if fail { throw KeyboardError.io(-1) }
    sent.append(bytes)
  }

  func exchange(_ bytes: [UInt8]) async throws -> [UInt8] {
    try send(bytes)
    return reply
  }
}

@MainActor
@Suite("Apex 3 TKL")
final class ApexKeyboardTests {
  private let suite = "GlitterDeckTests." + UUID().uuidString
  private let defaults: UserDefaults

  init() {
    defaults = UserDefaults(suiteName: suite)!
  }

  isolated deinit {
    defaults.removePersistentDomain(forName: suite)
  }

  @Test("fixed color fills all eight RGB zones")
  func fixed() throws {
    var settings = ApexKeyboardLightingSettings(brightness: 16)
    settings.mode = .fixed
    settings.color = LightingColor(red: 90, green: 70, blue: 110)
    let report = try #require(settings.effectReport)
    #expect(report.count == 64)
    #expect(report.prefix(2) == [0x21, 0xFF])
    for offset in stride(from: 2, to: 26, by: 3) {
      #expect(report[offset ..< offset + 3] == [90, 70, 110])
    }
    #expect(report[26...].allSatisfy { $0 == 0 })
  }

  @Test("the first connection reads brightness without overwriting an unknown effect")
  func firstConnection() async throws {
    let transport = FakeApexKeyboardTransport()
    let controller = ApexKeyboardController(transport: transport, defaults: defaults)
    var current = try await controller.load()
    #expect(current.mode == nil)
    #expect(current.brightness == 12)
    #expect(transport.sent == [[0xA3] + Array(repeating: 0, count: 63)])
    current.brightness = 6
    try controller.apply(current)
    #expect(transport.sent.count == 2)
    #expect(transport.sent.last == [0x23, 6] + Array(repeating: 0, count: 62))
  }

  @Test("eight zones are sent in RGB order and restored after a reconnect")
  func zoneOrder() async throws {
    let transport = FakeApexKeyboardTransport()
    let controller = ApexKeyboardController(transport: transport, defaults: defaults)
    var current = try await controller.load()
    current.mode = .zones
    for index in 0 ..< 8 {
      current[zone: index] = LightingColor(red: UInt8(index), green: 128, blue: 200)
    }
    try controller.apply(current)
    let report = try #require(transport.sent.last)
    #expect(report.count == 64)
    #expect(report.prefix(2) == [0x21, 0xFF])
    for index in 0 ..< 8 {
      let offset = 2 + index * 3
      #expect(report[offset ..< offset + 3] == [UInt8(index), 128, 200])
    }
    #expect(report[26...].allSatisfy { $0 == 0 })
    transport.sent = []
    transport.isConnected = false
    #expect(throws: KeyboardError.notConnected) { try controller.apply(current) }
    transport.isConnected = true
    let restored = try await controller.load()
    #expect(restored == current)
    #expect(transport.sent == [report, [0x23, 12] + Array(repeating: 0, count: 62)])
  }

  @Test("wave and off preserve custom colors and avoid repeated reports")
  func effects() async throws {
    let transport = FakeApexKeyboardTransport()
    let controller = ApexKeyboardController(transport: transport, defaults: defaults)
    var current = try await controller.load()
    current.mode = .rainbowWave
    try controller.apply(current)
    try controller.apply(current)
    current.mode = .off
    try controller.apply(current)
    #expect(transport.sent.count == 3)
    #expect(transport.sent[1] == [0x22, 0xFF] + Array(repeating: 0, count: 62))
    #expect(transport.sent[2] == [0x21, 0xFF] + Array(repeating: 0, count: 62))
  }

  @Test("invalid brightness replies fail without changing the device")
  func invalidReplies() async throws {
    let transport = FakeApexKeyboardTransport()
    let controller = ApexKeyboardController(transport: transport, defaults: defaults)
    for bytes: [UInt8] in [[], [0xA3], [0xA3, 17] + Array(repeating: 0, count: 62), Array(repeating: 0, count: 64)] {
      transport.reply = bytes
      await #expect(throws: KeyboardError.unexpectedReply) { try await controller.load() }
    }
    #expect(transport.sent.allSatisfy { $0.first == 0xA3 })
  }

  @Test("invalid local settings are ignored and failed changes are never restored")
  func invalidSettings() async throws {
    let transport = FakeApexKeyboardTransport()
    let controller = ApexKeyboardController(transport: transport, defaults: defaults)
    var invalid = ApexKeyboardLightingSettings(brightness: 17)
    invalid.mode = .off
    try defaults.set(JSONEncoder().encode(invalid), forKey: "SteelSeries.Apex3TKL.lighting.v1")
    var current = try await controller.load()
    #expect(current.mode == nil)
    #expect(throws: KeyboardError.unexpectedReply) { try controller.apply(invalid) }
    #expect(transport.sent.count == 1)
    current.brightness = 0
    try controller.apply(current)
    #expect(transport.sent.last?.prefix(2) == [0x23, 0])
    current.brightness = 16
    transport.fail = true
    #expect(throws: KeyboardError.io(-1)) { try controller.apply(current) }
    transport.fail = false
    let restored = try await controller.load()
    #expect(restored.brightness == 0)
    #expect(restored.mode == nil)
  }
}
