import GlitterCore
import SteelSeriesKit
import SwiftUI

struct ApexKeyboardLightingView: View {
  @Bindable var viewModel: ApexKeyboardLightingViewModel

  var body: some View {
    let status = viewModel.status
    Form {
      Section {
        StatusView(status: status, device: .apex, onRetry: viewModel.retry)
      }

      if status == .ready {
        ApexKeyboardEffectView(settings: $viewModel.settings)
      }
    }
    .formStyle(.grouped)
  }
}

private struct ApexKeyboardEffectView: View {
  typealias Mode = ApexKeyboardLightingSettings.Mode
  @Binding var settings: ApexKeyboardLightingSettings

  var body: some View {
    Section("Effect") {
      Picker("Mode", selection: $settings.mode) {
        if settings.mode == nil {
          Text("Current lighting").tag(nil as Mode?)
        }
        Text("Fixed").tag(Mode.fixed)
        Text("Eight Zones").tag(Mode.zones)
        Text("Rainbow Wave").tag(Mode.rainbowWave)
        Text("Off").tag(Mode.off)
      }

      if settings.mode != .off {
        Slider(
          value: Binding(
            get: { Double(settings.brightness) },
            set: { settings.brightness = Int($0.rounded()) }
          ),
          in: 0 ... Double(ApexKeyboardLightingSettings.brightnessRange.upperBound),
          step: 1
        ) {
          Text("Brightness")
        }
      }

      if settings.mode == .fixed {
        ColorPicker("Color", selection: colorBinding($settings.color), supportsOpacity: false)
      }
    }

    if settings.mode == .zones {
      Section("Zones from left to right") {
        HStack(spacing: 4) {
          ForEach(0 ..< ApexKeyboardLightingSettings.zoneCount, id: \.self) { index in
            VStack(spacing: 6) {
              ColorPicker(
                "Zone \(index + 1)",
                selection: colorBinding($settings[zone: index]),
                supportsOpacity: false
              )
              .labelsHidden()
              .controlSize(.small)
              Text("\(index + 1)")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
          }
        }
      }
    }

    Section {
      Text(
        "GlitterDeck saves your lighting on this Mac and restores it at launch or when you reconnect the keyboard."
      )
      .font(.callout)
      .foregroundStyle(.secondary)
    }
  }

  private func colorBinding(_ color: Binding<LightingColor>) -> Binding<Color> {
    Binding(get: { Color(color.wrappedValue) }, set: { color.wrappedValue = LightingColor($0) })
  }
}
