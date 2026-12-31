/// One 64-byte HID report in the keyboard's configuration protocol.
///
/// Layout:
/// - byte 0: report ID (`0x04`)
/// - bytes 1–2: little-endian sum of bytes 3–63
/// - byte 3: command
/// - byte 4: number of bytes to read, or number of payload bytes to write
/// - bytes 5–6: little-endian offset into the addressed configuration area
/// - byte 7: zero
/// - bytes 8–63: payload
public struct KeyboardConfigPacket: Equatable, Sendable {
  public static let size = 64
  public static let reportID: UInt8 = 0x04
  public static let payloadStart = 8
  public static let maxPayloadLength = size - payloadStart

  public let bytes: [UInt8]

  public static let begin = KeyboardConfigPacket(command: .begin, length: 0, offset: 0, payload: [])
  public static let end = KeyboardConfigPacket(command: .end, length: 0, offset: 0, payload: [])

  /// A request for `count` bytes starting at `offset`.
  public static func read(_ command: KeyboardConfigCommand, offset: UInt16, count: UInt8) -> KeyboardConfigPacket {
    KeyboardConfigPacket(command: command, length: count, offset: offset, payload: [])
  }

  /// A write of `payload` starting at `offset`.
  public static func write(_ command: KeyboardConfigCommand, offset: UInt16, payload: [UInt8]) -> KeyboardConfigPacket {
    precondition(payload.count <= maxPayloadLength, "payload does not fit in one packet")
    return KeyboardConfigPacket(command: command, length: UInt8(payload.count), offset: offset, payload: payload)
  }

  private init(command: KeyboardConfigCommand, length: UInt8, offset: UInt16, payload: [UInt8]) {
    var bytes = [UInt8](repeating: 0, count: Self.size)
    bytes[0] = Self.reportID
    bytes[3] = command.rawValue
    bytes[4] = length
    bytes[5] = UInt8(offset & 0xFF)
    bytes[6] = UInt8(offset >> 8)
    bytes.replaceSubrange(Self.payloadStart ..< Self.payloadStart + payload.count, with: payload)
    let checksum = bytes[3...].reduce(UInt16(0)) { $0 &+ UInt16($1) }
    bytes[1] = UInt8(checksum & 0xFF)
    bytes[2] = UInt8(checksum >> 8)
    self.bytes = bytes
  }
}
