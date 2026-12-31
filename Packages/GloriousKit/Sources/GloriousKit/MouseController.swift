/// Serializes the mouse's feature-report transactions away from the main actor.
public actor MouseController {
  private let transport: any MouseTransport

  init(transport: sending any MouseTransport) {
    self.transport = transport
  }

  public func readLighting() throws -> MouseLightingSettings {
    let profile = try activeProfile()
    return try MouseLightingSettings(report: configuration(profile: profile), profile: profile)
  }

  /// Commits once, then returns the settings confirmed by the mouse.
  @discardableResult
  public func writeLighting(_ settings: MouseLightingSettings) async throws -> MouseLightingSettings {
    guard settings.hasChanges else { return settings }
    guard try activeProfile() == settings.profile else { throw MouseError.settingsChanged }
    let report = try configuration(profile: settings.profile)
    let output = try settings.writeReport(updating: report)
    try Task.checkCancellation()
    try transport.setFeature(output)

    // The device can briefly return its previous profile data while saving.
    // Retry the read only, never the persistent write.
    try await Task.sleep(for: .milliseconds(80))
    if let confirmed = try? readLighting(), confirmed.confirms(settings) { return confirmed }
    try await Task.sleep(for: .milliseconds(150))
    let confirmed = try readLighting()
    guard confirmed.confirms(settings) else { throw MouseError.verificationFailed }
    return confirmed
  }

  private func activeProfile() throws -> UInt8 {
    try transport.setFeature([5, 2, 0, 0, 0, 0])
    let reply = try transport.getFeature(id: 5, length: 6)
    guard reply.count == 6, reply[0] == 5, reply[1] == 2, (1 ... 3).contains(reply[2]) else {
      throw MouseError.unexpectedReply
    }
    return reply[2]
  }

  private func configuration(profile: UInt8) throws -> [UInt8] {
    try transport.setFeature([5, profile << 4 | 1, 0, 0, 0, 0])
    return try transport.getFeature(id: 4, length: 520)
  }
}
