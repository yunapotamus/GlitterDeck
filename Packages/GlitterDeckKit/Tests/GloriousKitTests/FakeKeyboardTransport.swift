import GlitterCore
@testable import GloriousKit

/// Records every packet sent and answers from a queue of canned replies (zeros when the queue is empty).
@MainActor
final class FakeKeyboardTransport: KeyboardTransport {
  var sent: [KeyboardConfigPacket] = []
  var replies: [[UInt8]] = []
  /// Index of the exchange that throws `KeyboardError.timeout`, if any.
  var failingExchange: Int?

  func exchange(_ packet: KeyboardConfigPacket) async throws -> [UInt8] {
    let index = sent.count
    sent.append(packet)
    if index == failingExchange { throw KeyboardError.timeout }
    return replies.isEmpty ? [UInt8](repeating: 0, count: KeyboardConfigPacket.size) : replies.removeFirst()
  }

  /// A reply whose payload area starts with `payload`.
  static func reply(payload: [UInt8]) -> [UInt8] {
    var bytes = [UInt8](repeating: 0, count: KeyboardConfigPacket.size)
    bytes[0] = KeyboardConfigPacket.reportID
    bytes.replaceSubrange(
      KeyboardConfigPacket.payloadStart ..< KeyboardConfigPacket.payloadStart + payload.count,
      with: payload
    )
    return bytes
  }
}
