import GlitterCore
@testable import GloriousKit
import Testing

@Suite("KeyboardLightingSettings")
struct KeyboardLightingSettingsTests {
  private let sample = KeyboardLightingSettings(
    mode: .breathing,
    brightness: 7,
    speed: .slow,
    direction: .left,
    rainbow: false,
    color: LightingColor(red: 0x10, green: 0x20, blue: 0x30)
  )

  @Test("encodes to the eight-byte block")
  func encode() {
    #expect(sample.block == [0x05, 0x07, 0x03, 0xFF, 0x00, 0x10, 0x20, 0x30])
  }

  @Test("decoding a block restores the value")
  func roundTrip() {
    #expect(KeyboardLightingSettings(block: sample.block) == sample)
  }

  @Test("brightness is clamped in both directions")
  func brightnessClamp() {
    var settings = sample
    settings.brightness = 42
    #expect(settings.block[1] == 9)
    settings.brightness = -1
    #expect(settings.block[1] == 0)
    #expect(KeyboardLightingSettings(block: [0x06, 0xFF, 0x01, 0x00, 0x00, 0, 0, 0])?.brightness == 9)
  }

  @Test("unknown mode or short block does not decode")
  func rejects() {
    #expect(KeyboardLightingSettings(block: [0x00, 0, 1, 0, 0, 0, 0, 0]) == nil)
    #expect(KeyboardLightingSettings(block: [0x06, 0, 1]) == nil)
  }
}
