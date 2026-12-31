/// Travel direction of an animated effect. Vertical effects read `left` as up and `right` as down.
public enum KeyboardLightingDirection: UInt8, CaseIterable, Sendable {
  case right = 0x00
  case left = 0xFF
}
