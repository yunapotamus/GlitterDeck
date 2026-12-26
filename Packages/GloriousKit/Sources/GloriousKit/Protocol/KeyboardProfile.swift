/// One of the keyboard's three onboard profiles.
public enum KeyboardProfile: Int, CaseIterable, Sendable {
  case first = 0
  case second = 1
  case third = 2

  /// Offset of this profile's lighting block within the lighting configuration area.
  public var lightingOffset: UInt16 {
    UInt16(rawValue) * 0x2A
  }
}
