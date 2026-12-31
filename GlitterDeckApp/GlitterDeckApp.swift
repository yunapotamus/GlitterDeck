import SwiftUI

@main
struct GlitterDeckApp: App {
  private enum Device { case keyboard, apex, mouse }

  @State private var keyboard = KeyboardLightingViewModel()
  @State private var apex = ApexKeyboardLightingViewModel()
  @State private var mouse = MouseLightingViewModel()
  @State private var selection: Device = .keyboard

  var body: some Scene {
    Window("GlitterDeck", id: "main") {
      VStack(spacing: 0) {
        Picker("Device", selection: $selection) {
          Text("GMMK").tag(Device.keyboard)
          Text("Apex 3 TKL").tag(Device.apex)
          Text("Model D").tag(Device.mouse)
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .padding()

        LightingFormLayout {
          switch selection {
          case .keyboard: KeyboardLightingView(viewModel: keyboard)
          case .apex: ApexKeyboardLightingView(viewModel: apex)
          case .mouse: MouseLightingView(viewModel: mouse)
          }
        }
      }
      .frame(width: 420)
      .task {
        keyboard.start()
        apex.start()
        mouse.start()
        if apex.isConnected {
          selection = .apex
        } else if mouse.isConnected {
          selection = .mouse
        }
      }
    }
    .windowResizability(.contentSize)
  }
}

/// Give the form a little room for rounding when AppKit sizes the window to whole points.
private struct LightingFormLayout: Layout {
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
    guard let form = subviews.first else { return .zero }
    let size = form.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
    return CGSize(width: size.width, height: ceil(size.height) + 4)
  }

  func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
    subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
  }
}
