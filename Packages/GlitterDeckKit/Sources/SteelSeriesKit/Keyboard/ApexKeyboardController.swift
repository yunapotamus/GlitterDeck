import Foundation
import GlitterCore

@MainActor
protocol ApexKeyboardTransport: AnyObject {
  var isConnected: Bool { get }
  var onConnectionChange: ((Bool) -> Void)? { get set }
  func reopen()
  func send(_ bytes: [UInt8]) throws
  func exchange(_ bytes: [UInt8]) async throws -> [UInt8]
}

extension HIDKeyboardConnection: ApexKeyboardTransport {}

/// Controls one SteelSeries Apex 3 TKL. The full-size Apex 3 uses a different protocol.
@MainActor
public final class ApexKeyboardController {
  private let transport: any ApexKeyboardTransport
  private let defaults: UserDefaults
  private static let preferencesKey = "SteelSeries.Apex3TKL.lighting.v1"
  private var applied: ApexKeyboardLightingSettings?

  public convenience init() {
    self.init(
      transport: HIDKeyboardConnection(
        vendorID: 0x1038,
        productID: 0x1622,
        usagePage: 0xFFC0,
        usage: 1,
        reportID: 0,
        replyCommand: 0xA3
      ),
      defaults: .standard
    )
  }

  init(transport: any ApexKeyboardTransport, defaults: UserDefaults) {
    self.transport = transport
    self.defaults = defaults
    transport.onConnectionChange = { [weak self] connected in
      self?.applied = nil
      self?.onConnectionChange?(connected)
    }
  }

  public var isConnected: Bool { transport.isConnected }
  public var onConnectionChange: ((Bool) -> Void)?

  public func reopen() {
    transport.reopen()
  }

  public func readBrightness() async throws -> Int {
    let reply = try await transport.exchange(ApexKeyboardLightingSettings.report(0xA3))
    guard reply.count == 64, reply[0] == 0xA3,
          ApexKeyboardLightingSettings.brightnessRange.contains(Int(reply[1]))
    else { throw KeyboardError.unexpectedReply }
    return Int(reply[1])
  }

  /// Reapply only settings previously selected in GlitterDeck. Never assume a default effect.
  public func load() async throws -> ApexKeyboardLightingSettings {
    applied = nil
    if let data = defaults.data(forKey: Self.preferencesKey),
       let saved = try? JSONDecoder().decode(ApexKeyboardLightingSettings.self, from: data),
       saved.isValid
    {
      try write(saved)
      return saved
    }
    let current = try await ApexKeyboardLightingSettings(brightness: readBrightness())
    try Task.checkCancellation()
    applied = current
    return current
  }

  public func apply(_ settings: ApexKeyboardLightingSettings) throws {
    try write(settings)
    try defaults.set(JSONEncoder().encode(settings), forKey: Self.preferencesKey)
  }

  private func write(_ settings: ApexKeyboardLightingSettings) throws {
    guard transport.isConnected else { throw KeyboardError.notConnected }
    guard settings.isValid else { throw KeyboardError.unexpectedReply }
    if let effect = settings.effectReport, effect != applied?.effectReport {
      try transport.send(effect)
    }
    if applied?.brightness != settings.brightness {
      try transport.send(ApexKeyboardLightingSettings.report(0x23, UInt8(settings.brightness)))
    }
    applied = settings
  }
}
