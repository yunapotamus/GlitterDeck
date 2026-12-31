import GlitterCore

/// A draft of the active profile's lighting. Each effect has its own stored parameters.
public struct MouseLightingSettings: Equatable, Sendable {
  public let profile: UInt8
  public var mode: MouseLightingMode
  public static let brightnessRange = 1 ... 4

  private static let lighting = 0x35 ... 0x80
  private let original: ArraySlice<UInt8>
  private var bytes: ArraySlice<UInt8>

  init(report: [UInt8], profile: UInt8) throws {
    guard report.count == 131 || report.count == 520,
          report[0] == 4, report[1] == (profile << 4 | 1),
          report[9] == 0x06,
          let mode = MouseLightingMode(rawValue: report[0x35])
    else { throw MouseError.unexpectedReply }

    self.profile = profile
    self.mode = mode
    original = report[Self.lighting]
    bytes = original
  }

  public var hasChanges: Bool {
    mode.rawValue != original[0x35] || bytes != original
  }

  public var brightness: Int {
    get {
      guard mode.supportsBrightness else { return mode == .off ? 0 : 4 }
      return min(max(Int(parameters >> 4), 1), 4)
    }
    set {
      guard mode.supportsBrightness else { return }
      let level = min(max(newValue, Self.brightnessRange.lowerBound), Self.brightnessRange.upperBound)
      parameters = parameters & 0x0F | UInt8(level) << 4
    }
  }

  public var speed: Int {
    get {
      guard mode.supportsSpeed else { return 0 }
      // The Model D plays a stored zero at full speed.
      let raw = Int(parameters & 0x0F)
      return (1 ... 3).contains(raw) ? raw : 3
    }
    set {
      guard mode.supportsSpeed else { return }
      parameters = parameters & 0xF0 | UInt8(min(max(newValue, 1), 3))
    }
  }

  private var parameters: UInt8 {
    get { mode.parameterOffset.map { bytes[$0] } ?? 0 }
    set {
      if let offset = mode.parameterOffset { bytes[offset] = newValue }
    }
  }

  public var movesUp: Bool {
    get { bytes[0x37] == 1 }
    set { bytes[0x37] = newValue ? 1 : 0 }
  }

  public var colorCount: Int {
    switch mode {
    case .fixed, .breathing: 1
    case .rave: 2
    case .multicolorBreathing: min(max(Int(bytes[0x3D]), 1), 7)
    default: 0
    }
  }

  /// Mouse LEDs store channels in red, blue, green order.
  public subscript(color index: Int) -> LightingColor {
    get {
      guard let start = mode.colorOffset, (0 ..< colorCount).contains(index) else {
        return LightingColor(red: 0, green: 0, blue: 0)
      }
      let offset = start + 3 * index
      return LightingColor(red: bytes[offset], green: bytes[offset + 2], blue: bytes[offset + 1])
    }
    set {
      guard let start = mode.colorOffset, (0 ..< colorCount).contains(index) else { return }
      let offset = start + 3 * index
      bytes[offset] = newValue.red
      bytes[offset + 1] = newValue.blue
      bytes[offset + 2] = newValue.green
    }
  }

  /// Keep edits made during a transfer, including a change back to the previous value.
  func includingEdits(from sent: Self, to latest: Self) -> Self {
    var next = self
    next.mode = latest.mode
    for index in Self.lighting where sent.bytes[index] != latest.bytes[index] {
      next.bytes[index] = latest.bytes[index]
    }
    return next
  }

  /// The firmware may normalize unused effect parameters. Verify the selected
  /// mode and the fields the user actually edited.
  func confirms(_ sent: Self) -> Bool {
    guard profile == sent.profile, mode == sent.mode else { return false }
    return Self.lighting.allSatisfy { index in
      sent.bytes[index] == sent.original[index] || bytes[index] == sent.bytes[index]
    }
  }

  /// Merge into a fresh read so changing the DPI stage while editing does not undo that change.
  func writeReport(updating report: [UInt8]) throws -> [UInt8] {
    let current = try Self(report: report, profile: profile)
    guard current.original == original else { throw MouseError.settingsChanged }
    var output = report
    output.replaceSubrange(Self.lighting, with: bytes)
    output[0x35] = mode.rawValue
    // The Model D stores 131 bytes including the header. The HID transfer is always 520 bytes.
    output[3] = 131 - 8
    output += repeatElement(0, count: 520 - output.count)
    return output
  }
}
