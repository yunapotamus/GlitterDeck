@testable import GlitterDeckKit

/// Records every packet sent and answers from a queue of canned replies (zeros when the queue is empty).
@MainActor
final class FakeTransport: KeyboardTransport {
  var sent: [ConfigPacket] = []
  var replies: [[UInt8]] = []
  /// Index of the exchange that throws `KeyboardError.timeout`, if any.
  var failingExchange: Int?

  func exchange(_ packet: ConfigPacket) async throws -> [UInt8] {
    let index = sent.count
    sent.append(packet)
    if index == failingExchange { throw KeyboardError.timeout }
    return replies.isEmpty ? [UInt8](repeating: 0, count: ConfigPacket.size) : replies.removeFirst()
  }

  /// A reply whose payload area starts with `payload`.
  static func reply(payload: [UInt8]) -> [UInt8] {
    var bytes = [UInt8](repeating: 0, count: ConfigPacket.size)
    bytes[0] = ConfigPacket.reportID
    bytes.replaceSubrange(ConfigPacket.payloadStart ..< ConfigPacket.payloadStart + payload.count, with: payload)
    return bytes
  }
}
