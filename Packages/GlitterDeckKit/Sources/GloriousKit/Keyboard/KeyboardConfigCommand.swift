/// Command byte of a configuration packet.
public enum KeyboardConfigCommand: UInt8, Sendable {
  /// Opens a write transaction.
  case begin = 0x01
  /// Closes a write transaction; the keyboard applies and stores the changes.
  case end = 0x02
  /// Reads the profile state block, which holds the active profile index.
  case readProfileState = 0x03
  /// Reads bytes from the lighting configuration area.
  case readLighting = 0x05
  /// Writes bytes to the lighting configuration area.
  case writeLighting = 0x06
}
