import GloriousKit
import SwiftUI

/// Connection state, plus the actions that resolve a missing Input Monitoring permission.
struct StatusView: View {
  let status: LightingViewModel.Status
  let profile: KeyboardProfile
  let onRequestPermission: () -> Void
  let onRetry: () -> Void

  var body: some View {
    switch status {
    case .needsPermission:
      VStack(alignment: .leading, spacing: 8) {
        Label("Input Monitoring access is required", systemImage: "lock")
        Text(
          "macOS requires this permission to talk to a keyboard. Glorious only sends lighting commands and never reads keystrokes. After granting access, macOS may ask you to quit and reopen the app."
        )
        .font(.callout)
        .foregroundStyle(.secondary)
        HStack {
          Button("Grant Access…", action: onRequestPermission)
          Button("Try Again", action: onRetry)
        }
      }
    case .disconnected:
      Label("Keyboard not connected", systemImage: "keyboard.badge.ellipsis")
        .foregroundStyle(.secondary)
    case .loading:
      Label("Reading keyboard…", systemImage: "keyboard")
        .foregroundStyle(.secondary)
    case .ready:
      Label("Connected — profile \(profile.rawValue + 1)", systemImage: "keyboard")
    case .failed(let message):
      HStack {
        Label(message, systemImage: "exclamationmark.triangle")
        Spacer()
        Button("Try Again", action: onRetry)
      }
    }
  }
}
