import GlitterCore

/// The eight RGB zones of the Apex 3 TKL run from left to right.
public struct ApexKeyboardLightingSettings: Codable, Equatable, Sendable {
  public enum Mode: String, Codable, Sendable {
    case fixed, zones, rainbowWave, off
  }

  public static let zoneCount = 8
  public static let brightnessRange = 0 ... 16

  /// The keyboard reports brightness only. Leave the existing effect alone until the user chooses one.
  public var mode: Mode?
  public var brightness: Int
  public var color = LightingColor(red: 255, green: 255, blue: 255)
  public private(set) var zones = [
    LightingColor(red: 255, green: 40, blue: 80),
    LightingColor(red: 255, green: 110, blue: 0),
    LightingColor(red: 255, green: 205, blue: 0),
    LightingColor(red: 55, green: 230, blue: 90),
    LightingColor(red: 0, green: 210, blue: 220),
    LightingColor(red: 20, green: 100, blue: 255),
    LightingColor(red: 125, green: 55, blue: 255),
    LightingColor(red: 235, green: 40, blue: 200),
  ]

  public init(brightness: Int) {
    self.brightness = brightness
  }

  public subscript(zone index: Int) -> LightingColor {
    get { zones[index] }
    set { zones[index] = newValue }
  }

  var isValid: Bool {
    Self.brightnessRange.contains(brightness) && zones.count == Self.zoneCount
  }

  /// Unnumbered HID output reports start with the command byte in IOKit.
  static func report(_ command: UInt8, _ value: UInt8 = 0) -> [UInt8] {
    [command, value] + Array(repeating: 0, count: 62)
  }

  var effectReport: [UInt8]? {
    let colors: [LightingColor]
    switch mode {
    case nil: return nil
    case .rainbowWave: return Self.report(0x22, 0xFF)
    case .fixed: colors = Array(repeating: color, count: Self.zoneCount)
    case .zones: colors = zones
    case .off: return Self.report(0x21, 0xFF)
    }
    var report = Self.report(0x21, 0xFF)
    for (index, rgb) in colors.enumerated() {
      let offset = 2 + index * 3
      report[offset] = rgb.red
      report[offset + 1] = rgb.green
      report[offset + 2] = rgb.blue
    }
    return report
  }
}
