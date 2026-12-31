import GlitterCore

/// Reads and writes lighting settings through a `KeyboardTransport`.
@MainActor
public final class KeyboardController {
  /// Index within a profile-state reply of the active profile number (payload byte 10).
  private static let activeProfileIndex = KeyboardConfigPacket.payloadStart + 10
  private static let profileStateLength: UInt8 = 0x2C

  private let transport: any KeyboardTransport

  public init(transport: any KeyboardTransport) {
    self.transport = transport
  }

  public func readActiveProfile() async throws -> KeyboardProfile {
    let reply = try await transport.exchange(
      .read(.readProfileState, offset: 0, count: Self.profileStateLength)
    )
    guard reply.count > Self.activeProfileIndex,
          let profile = KeyboardProfile(rawValue: Int(reply[Self.activeProfileIndex]))
    else { throw KeyboardError.unexpectedReply }
    return profile
  }

  public func readLighting(profile: KeyboardProfile) async throws -> KeyboardLightingSettings {
    let reply = try await transport.exchange(
      .read(.readLighting, offset: profile.lightingOffset, count: UInt8(KeyboardLightingSettings.encodedLength))
    )
    guard let settings = KeyboardLightingSettings(block: Array(reply.dropFirst(KeyboardConfigPacket.payloadStart)))
    else {
      throw KeyboardError.unexpectedReply
    }
    return settings
  }

  /// Stores `settings` in `profile`. The keyboard shows them immediately if `profile` is active.
  public func writeLighting(_ settings: KeyboardLightingSettings, profile: KeyboardProfile) async throws {
    _ = try await transport.exchange(.begin)
    do {
      for write in settings.fieldWrites {
        _ = try await transport.exchange(
          .write(.writeLighting, offset: profile.lightingOffset + write.offset, payload: write.bytes)
        )
      }
    } catch {
      // Close the transaction so the keyboard is not left waiting for more writes.
      _ = try? await transport.exchange(.end)
      throw error
    }
    _ = try await transport.exchange(.end)
  }
}
