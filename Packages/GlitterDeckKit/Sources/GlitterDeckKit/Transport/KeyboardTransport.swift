/// Sends configuration packets to the keyboard and returns its replies.
@MainActor
public protocol KeyboardTransport: AnyObject {
  /// Sends `packet` and returns the keyboard's 64-byte reply, report ID first.
  ///
  /// The keyboard answers every configuration packet, so a reply is awaited for writes as well.
  func exchange(_ packet: KeyboardConfigPacket) async throws -> [UInt8]
}
