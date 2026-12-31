import GlitterCore
import GloriousKit
import SwiftUI

struct MouseLightingView: View {
  let viewModel: MouseLightingViewModel

  var body: some View {
    let status = viewModel.status
    Form {
      Section {
        StatusView(
          status: status,
          device: .mouse(viewModel.editor?.settings.profile),
          onRetry: viewModel.retry
        )
      }

      if let editor = viewModel.editor {
        @Bindable var editor = editor
        MouseEffectView(settings: $editor.settings)
      }
    }
    .formStyle(.grouped)
  }
}

private struct MouseEffectView: View {
  @Binding var settings: MouseLightingSettings

  var body: some View {
    Section("Effect") {
      Picker("Mode", selection: $settings.mode) {
        ForEach(MouseLightingMode.allCases, id: \.self) { mode in
          Text(mode.title).tag(mode)
        }
      }
      if settings.mode.supportsBrightness {
        Slider(
          value: Binding(
            get: { Double(settings.brightness) },
            set: { settings.brightness = Int($0.rounded()) }
          ),
          in: Double(MouseLightingSettings.brightnessRange.lowerBound) ...
            Double(MouseLightingSettings.brightnessRange.upperBound),
          step: 1
        ) {
          Text("Brightness")
        }
      }
      if settings.mode.supportsSpeed {
        Picker("Speed", selection: $settings.speed) {
          Text("Slow").tag(1)
          Text("Medium").tag(2)
          Text("Fast").tag(3)
        }
        .pickerStyle(.segmented)
      }
      if settings.mode == .glorious {
        Picker("Direction", selection: $settings.movesUp) {
          Text("Down").tag(false)
          Text("Up").tag(true)
        }
        .pickerStyle(.segmented)
      }
    }

    if settings.colorCount > 0 {
      Section("Color") {
        ForEach(0 ..< settings.colorCount, id: \.self) { index in
          ColorPicker(
            settings.colorCount == 1 ? "Color" : "Color \(index + 1)",
            selection: Binding(
              get: { Color(settings[color: index]) },
              set: { settings[color: index] = LightingColor($0) }
            ),
            supportsOpacity: false
          )
        }
      }
    }
  }
}

private extension MouseLightingMode {
  var title: LocalizedStringKey {
    switch self {
    case .glorious: "Glorious (Rainbow)"
    case .spectrum: "Spectrum Cycle"
    case .multicolorBreathing: "Breathing (Color Cycle)"
    case .fixed: "Fixed"
    case .breathing: "Breathing"
    case .tail: "Tail"
    case .rave: "Rave"
    case .wave: "Wave"
    case .off: "Off"
    }
  }
}
