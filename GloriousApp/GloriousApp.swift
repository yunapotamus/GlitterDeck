import SwiftUI

@main
struct GloriousApp: App {
  @State private var viewModel = LightingViewModel()

  var body: some Scene {
    Window("Glorious", id: "main") {
      LightingView(viewModel: viewModel)
        .task { viewModel.start() }
    }
    .windowResizability(.contentSize)
  }
}
