import GloriousKit
import SwiftUI

struct LightingView: View {
  @Bindable var viewModel: LightingViewModel

  var body: some View {
    let status = viewModel.status
    let rainbow = viewModel.settings.rainbow

    Form {
      Section {
        StatusView(
          status: status,
          profile: viewModel.profile,
          onRequestPermission: viewModel.requestPermission,
          onRetry: viewModel.retryAfterPermissionChange
        )
      }

      Group {
        Section("Effect") {
          Picker("Mode", selection: $viewModel.settings.mode) {
            ForEach(LightingMode.allCases, id: \.self) { mode in
              Text(mode.title).tag(mode)
            }
          }
          Slider(
            value: brightness,
            in: Double(LightingSettings.brightnessRange.lowerBound) ...
              Double(LightingSettings.brightnessRange.upperBound),
            step: 1
          ) {
            Text("Brightness")
          }
          Picker("Speed", selection: $viewModel.settings.speed) {
            Text("Slowest").tag(LightingSpeed.slowest)
            Text("Slow").tag(LightingSpeed.slow)
            Text("Fast").tag(LightingSpeed.fast)
            Text("Fastest").tag(LightingSpeed.fastest)
          }
          .pickerStyle(.segmented)
          Picker("Direction", selection: $viewModel.settings.direction) {
            Text("Left / Up").tag(LightingDirection.left)
            Text("Right / Down").tag(LightingDirection.right)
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
    .frame(width: 420)
    .fixedSize(horizontal: false, vertical: true)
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
