/// Animation speed. Raw values are the keyboard's per-step delay, so a smaller raw value is faster.
public enum KeyboardLightingSpeed: UInt8, CaseIterable, Sendable {
  case fastest = 0x01
  case fast = 0x02
  case slow = 0x03
  case slowest = 0x04
}
