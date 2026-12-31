@testable import GlitterDeckKit
import Testing

/// Expected bytes are packets captured from the vendor software, as documented by the
/// open-source rgb_keyboard project for this keyboard family.
@Suite("KeyboardConfigPacket")
struct KeyboardConfigPacketTests {
  private func prefix(_ packet: KeyboardConfigPacket, _ count: Int = 11) -> [UInt8] {
    Array(packet.bytes.prefix(count))
  }

  @Test("every packet is 64 bytes and zero-padded")
  func size() {
    let packet = KeyboardConfigPacket.write(.writeLighting, offset: 0, payload: [0x06])
    #expect(packet.bytes.count == 64)
    #expect(packet.bytes[9...].allSatisfy { $0 == 0 })
  }

  @Test("begin and end")
  func transactionMarkers() {
    #expect(prefix(.begin) == [0x04, 0x01, 0x00, 0x01, 0, 0, 0, 0, 0, 0, 0])
    #expect(prefix(.end) == [0x04, 0x02, 0x00, 0x02, 0, 0, 0, 0, 0, 0, 0])
  }

  @Test("single-byte lighting write")
  func modeWrite() {
    let packet = KeyboardConfigPacket.write(.writeLighting, offset: 0, payload: [KeyboardLightingMode.fixed.rawValue])
    #expect(prefix(packet) == [0x04, 0x0D, 0x00, 0x06, 0x01, 0x00, 0x00, 0x00, 0x06, 0, 0])
  }

  @Test("checksum carries into the high byte")
  func checksumCarry() {
    let packet = KeyboardConfigPacket.write(
      .writeLighting,
      offset: 3,
      payload: [KeyboardLightingDirection.left.rawValue]
    )
    #expect(prefix(packet) == [0x04, 0x09, 0x01, 0x06, 0x01, 0x03, 0x00, 0x00, 0xFF, 0, 0])
  }

  @Test("read requests carry a length and no payload")
  func reads() {
    #expect(prefix(.read(.readProfileState, offset: 0, count: 0x2C)) == [
      0x04,
      0x2F,
      0x00,
      0x03,
      0x2C,
      0,
      0,
      0,
      0,
      0,
      0,
    ])
    #expect(
      prefix(.read(.readLighting, offset: KeyboardProfile.third.lightingOffset, count: 0x38))
        == [0x04, 0x91, 0x00, 0x05, 0x38, 0x54, 0, 0, 0, 0, 0]
    )
  }

  @Test("profile offsets")
  func profileOffsets() {
    #expect(KeyboardProfile.allCases.map(\.lightingOffset) == [0x00, 0x2A, 0x54])
  }
}
