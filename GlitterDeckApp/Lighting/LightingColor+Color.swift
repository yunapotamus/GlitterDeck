import AppKit
import GlitterDeckKit
import SwiftUI

extension Color {
  init(_ color: LightingColor) {
    self.init(
      .sRGB,
      red: Double(color.red) / 255,
      green: Double(color.green) / 255,
      blue: Double(color.blue) / 255
    )
  }
}

extension LightingColor {
  /// The nearest 8-bit sRGB color; black when `color` has no sRGB representation.
  init(_ color: Color) {
    let converted = NSColor(color).usingColorSpace(.sRGB)
    func channel(_ value: CGFloat?) -> UInt8 {
      UInt8((min(max(value ?? 0, 0), 1) * 255).rounded())
    }
    self.init(
      red: channel(converted?.redComponent),
      green: channel(converted?.greenComponent),
      blue: channel(converted?.blueComponent)
    )
  }
}
