import GlitterDeckKit
import SwiftUI

extension KeyboardLightingMode {
  var title: LocalizedStringKey {
    switch self {
    case .horizontalWave: "Horizontal Wave"
    case .pulse: "Pulse"
    case .hurricane: "Hurricane"
    case .breathingCycle: "Breathing (Color Cycle)"
    case .breathing: "Breathing"
    case .fixed: "Fixed"
    case .reactiveSingle: "Reactive (Single Key)"
    case .reactiveRipple: "Reactive (Ripple)"
    case .reactiveHorizontal: "Reactive (Row)"
    case .waterfall: "Waterfall"
    case .swirl: "Swirl"
    case .verticalWave: "Vertical Wave"
    case .sine: "Sine"
    case .vortex: "Vortex"
    case .rain: "Rain"
    case .diagonalWave: "Diagonal Wave"
    case .reactiveColor: "Reactive (Color)"
    case .ripple: "Ripple"
    case .off: "Off"
    case .custom: "Custom (Stored Per-Key Colors)"
    }
  }
}
