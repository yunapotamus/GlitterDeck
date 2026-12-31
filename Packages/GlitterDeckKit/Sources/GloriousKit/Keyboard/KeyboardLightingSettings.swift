import GlitterCore

/// The lighting state of one profile.
///
/// On the keyboard this is eight consecutive bytes at the start of the profile's lighting block:
/// mode, brightness, speed, direction, rainbow flag, red, green, blue.
public struct KeyboardLightingSettings: Equatable, Sendable {
  public static let brightnessRange = 0 ... 9
  public static let encodedLength = 8

  public var mode: KeyboardLightingMode
  /// Clamped to `brightnessRange` when encoded.
  public var brightness: Int
  public var speed: KeyboardLightingSpeed
  public var direction: KeyboardLightingDirection
  /// When set, effects cycle through colors and `color` is ignored.
  public var rainbow: Bool
  public var color: LightingColor

  public init(
    mode: KeyboardLightingMode,
    brightness: Int,
    speed: KeyboardLightingSpeed,
    direction: KeyboardLightingDirection,
    rainbow: Bool,
    color: LightingColor
  ) {
    self.mode = mode
    self.brightness = brightness
    self.speed = speed
    self.direction = direction
    self.rainbow = rainbow
    self.color = color
  }

  /// Decodes the first `encodedLength` bytes of a lighting block.
  ///
  /// Returns `nil` when the block is too short or names a mode this type does not know. Out-of-range
  /// brightness is clamped, and an unknown speed or direction byte decodes as `fastest` / `right`.
  public init?(block: [UInt8]) {
    guard block.count >= Self.encodedLength, let mode = KeyboardLightingMode(rawValue: block[0]) else { return nil }
    self.mode = mode
    brightness = min(Int(block[1]), Self.brightnessRange.upperBound)
    speed = KeyboardLightingSpeed(rawValue: block[2]) ?? .fastest
    direction = KeyboardLightingDirection(rawValue: block[3]) ?? .right
    rainbow = block[4] != 0
    color = LightingColor(red: block[5], green: block[6], blue: block[7])
  }

  /// The eight bytes this value occupies on the keyboard.
  public var block: [UInt8] {
    let clampedBrightness = min(max(brightness, Self.brightnessRange.lowerBound), Self.brightnessRange.upperBound)
    return [
      mode.rawValue,
      UInt8(clampedBrightness),
      speed.rawValue,
      direction.rawValue,
      rainbow ? 1 : 0,
      color.red,
      color.green,
      color.blue,
    ]
  }

  /// The writes that store this value, one per field, as (offset within the lighting block, bytes).
  var fieldWrites: [(offset: UInt16, bytes: [UInt8])] {
    let block = block
    return [
      (0, [block[0]]),
      (1, [block[1]]),
      (2, [block[2]]),
      (3, [block[3]]),
      (4, [block[4]]),
      (5, Array(block[5 ... 7])),
    ]
  }
}
