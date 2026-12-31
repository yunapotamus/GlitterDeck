import GlitterCore
@testable import GloriousKit
import Testing

@MainActor
@Suite("KeyboardController")
struct KeyboardControllerTests {
  private let settings = KeyboardLightingSettings(
    mode: .fixed,
    brightness: 5,
    speed: .slowest,
    direction: .right,
    rainbow: true,
    color: LightingColor(red: 1, green: 2, blue: 3)
  )

  @Test("a lighting write is one transaction with a packet per field")
  func writeSequence() async throws {
    let transport = FakeKeyboardTransport()
    try await KeyboardController(transport: transport).writeLighting(settings, profile: .second)

    let base = KeyboardProfile.second.lightingOffset
    #expect(transport.sent == [
      .begin,
      .write(.writeLighting, offset: base, payload: [0x06]),
      .write(.writeLighting, offset: base + 1, payload: [5]),
      .write(.writeLighting, offset: base + 2, payload: [4]),
      .write(.writeLighting, offset: base + 3, payload: [0]),
      .write(.writeLighting, offset: base + 4, payload: [1]),
      .write(.writeLighting, offset: base + 5, payload: [1, 2, 3]),
      .end,
    ])
  }

  @Test("a failed write still closes the transaction")
  func writeFailureEnds() async {
    let transport = FakeKeyboardTransport()
    transport.failingExchange = 2
    await #expect(throws: KeyboardError.timeout) {
      try await KeyboardController(transport: transport).writeLighting(settings, profile: .first)
    }
    #expect(transport.sent.last == .end)
  }

  @Test("reads lighting from the reply payload")
  func readLighting() async throws {
    let transport = FakeKeyboardTransport()
    transport.replies = [FakeKeyboardTransport.reply(payload: settings.block)]
    let read = try await KeyboardController(transport: transport).readLighting(profile: .third)
    #expect(read == settings)
    #expect(transport.sent == [.read(.readLighting, offset: 0x54, count: 8)])
  }

  @Test("reads the active profile from payload byte 10")
  func readActiveProfile() async throws {
    let transport = FakeKeyboardTransport()
    transport.replies = [FakeKeyboardTransport.reply(payload: [
      0x55,
      0xAA,
      0xFF,
      0x02,
      0x45,
      0x0C,
      0x2F,
      0x65,
      0x03,
      0x01,
      0x02,
    ])]
    #expect(try await KeyboardController(transport: transport).readActiveProfile() == .third)
  }

  @Test("an out-of-range profile number is an unexpected reply")
  func badProfile() async {
    let transport = FakeKeyboardTransport()
    transport.replies = [FakeKeyboardTransport.reply(payload: [UInt8](repeating: 9, count: 16))]
    await #expect(throws: KeyboardError.unexpectedReply) {
      try await KeyboardController(transport: transport).readActiveProfile()
    }
  }
}
