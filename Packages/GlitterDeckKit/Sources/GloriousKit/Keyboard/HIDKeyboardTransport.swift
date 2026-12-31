import GlitterCore

/// The SONiX GMMK uses numbered reports for both requests and replies.
@MainActor
public final class HIDKeyboardTransport: KeyboardTransport {
  private let connection = HIDKeyboardConnection(
    vendorID: 0x0C45,
    productID: 0x652F,
    usagePage: 0xFF1C,
    usage: 0x92,
    reportID: KeyboardConfigPacket.reportID
  )

  public init() {}

  public var isConnected: Bool { connection.isConnected }

  public var onConnectionChange: ((Bool) -> Void)? {
    get { connection.onConnectionChange }
    set { connection.onConnectionChange = newValue }
  }

  public func reopen() { connection.reopen() }

  public func invalidate() { connection.invalidate() }

  public func exchange(_ packet: KeyboardConfigPacket) async throws -> [UInt8] {
    try await connection.exchange(packet.bytes)
  }
}
