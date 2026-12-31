import GlitterCore
import GloriousKit
import SwiftUI

struct KeyboardLightingView: View {
  @Bindable var viewModel: KeyboardLightingViewModel

  var body: some View {
    let status = viewModel.status
    let rainbow = viewModel.settings.rainbow

    Form {
      Section {
        StatusView(
          status: status,
          device: .keyboard(viewModel.profile),
          onRetry: viewModel.retryAfterPermissionChange
        )
      }

      Group {
        Section("Effect") {
          Picker("Mode", selection: $viewModel.settings.mode) {
            ForEach(KeyboardLightingMode.allCases, id: \.self) { mode in
              Text(mode.title).tag(mode)
            }
          }
          Slider(
            value: brightness,
            in: Double(KeyboardLightingSettings.brightnessRange.lowerBound) ...
              Double(KeyboardLightingSettings.brightnessRange.upperBound),
            step: 1
          ) {
            Text("Brightness")
          }
          Picker("Speed", selection: $viewModel.settings.speed) {
            Text("Slowest").tag(KeyboardLightingSpeed.slowest)
            Text("Slow").tag(KeyboardLightingSpeed.slow)
            Text("Fast").tag(KeyboardLightingSpeed.fast)
            Text("Fastest").tag(KeyboardLightingSpeed.fastest)
          }
          .pickerStyle(.segmented)
          Picker("Direction", selection: $viewModel.settings.direction) {
            Text("Left / Up").tag(KeyboardLightingDirection.left)
            Text("Right / Down").tag(KeyboardLightingDirection.right)
          }
          .pickerStyle(.segmented)
        }

        Section("Color") {
          Toggle("Rainbow", isOn: $viewModel.settings.rainbow)
          ColorPicker("Color", selection: color, supportsOpacity: false)
            .disabled(rainbow)
        }
      }
      .disabled(status != .ready)
    }
    .formStyle(.grouped)
  }

  private var brightness: Binding<Double> {
    Binding(
      get: { Double(viewModel.settings.brightness) },
      set: { viewModel.settings.brightness = Int($0.rounded()) }
    )
  }

  private var color: Binding<Color> {
    Binding(
      get: { Color(viewModel.settings.color) },
      set: { viewModel.settings.color = LightingColor($0) }
    )
  }
}
