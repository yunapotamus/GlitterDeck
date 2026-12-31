/// A built-in lighting effect. Raw values are the keyboard's mode numbers.
public enum KeyboardLightingMode: UInt8, CaseIterable, Sendable {
  case horizontalWave = 0x01
  case pulse = 0x02
  case hurricane = 0x03
  case breathingCycle = 0x04
  case breathing = 0x05
  case fixed = 0x06
  case reactiveSingle = 0x07
  case reactiveRipple = 0x08
  case reactiveHorizontal = 0x09
  case waterfall = 0x0A
  case swirl = 0x0B
  case verticalWave = 0x0C
  case sine = 0x0D
  case vortex = 0x0E
  case rain = 0x0F
  case diagonalWave = 0x10
  case reactiveColor = 0x11
  case ripple = 0x12
  case off = 0x13
  /// Shows the per-key colors stored on the keyboard.
  case custom = 0x14
}
