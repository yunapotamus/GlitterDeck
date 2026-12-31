import Foundation
import GlitterCore
import Testing

@Suite("Shared lighting colors")
struct LightingColorTests {
  @Test("RGB components round-trip through local preferences")
  func roundTrip() throws {
    let color = LightingColor(red: 0, green: 127, blue: 255)
    let data = try JSONEncoder().encode(color)
    #expect(try JSONDecoder().decode(LightingColor.self, from: data) == color)
  }
}
