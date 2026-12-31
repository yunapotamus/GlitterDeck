/// Lighting effects offered by the wired Model D.
public enum MouseLightingMode: UInt8, CaseIterable, Sendable {
  case glorious = 0x01
  case spectrum = 0x05
  case multicolorBreathing = 0x03
  case fixed = 0x02
  case breathing = 0x0A
  case tail = 0x04
  case rave = 0x07
  case wave = 0x09
  case off = 0x00

  public var supportsBrightness: Bool {
    switch self {
    case .fixed, .tail, .rave, .wave: true
    case .glorious, .spectrum, .multicolorBreathing, .breathing, .off: false
    }
  }

  public var supportsSpeed: Bool {
    self != .fixed && self != .off
  }

  /// Offset of the packed brightness and speed, including the report ID.
  var parameterOffset: Int? {
    switch self {
    case .glorious: 0x36
    case .fixed: 0x38
    case .multicolorBreathing: 0x3C
    case .tail: 0x53
    case .spectrum: 0x54
    case .rave: 0x74
    case .wave: 0x7C
    case .breathing: 0x7D
    case .off: nil
    }
  }

  var colorOffset: Int? {
    switch self {
    case .fixed: 0x39
    case .multicolorBreathing: 0x3E
    case .rave: 0x75
    case .breathing: 0x7E
    default: nil
    }
  }
}
