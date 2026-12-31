import AppKit
import GlitterDeckKit
import SwiftUI

enum LightingStatus: Equatable {
  case needsPermission
  case disconnected
  case loading
  case ready
  case failed(String)
}

struct StatusView: View {
  enum Device {
    case keyboard(KeyboardProfile)
    case mouse(UInt8?)
  }

  let status: LightingStatus
  let device: Device
  let onRetry: () -> Void

  var body: some View {
    switch status {
    case .needsPermission:
      VStack(alignment: .leading, spacing: 8) {
        Label("Input Monitoring access is required", systemImage: "lock")
        Text(
          "The lighting controls share a USB interface with keyboard input. GlitterDeck never reads keystrokes. After granting access, macOS may ask you to quit and reopen the app."
        )
        .font(.callout)
        .foregroundStyle(.secondary)
        HStack {
          Button("Grant Access…", action: requestPermission)
          Button("Try Again", action: onRetry)
        }
      }
    case .disconnected:
      switch device {
      case .keyboard:
        Label("Keyboard not connected", systemImage: "keyboard.badge.ellipsis")
          .foregroundStyle(.secondary)
      case .mouse:
        Label("Wired Model D not connected", systemImage: "computermouse")
          .foregroundStyle(.secondary)
      }
    case .loading:
      switch device {
      case .keyboard: Label("Reading keyboard…", systemImage: "keyboard")
      case .mouse: Label("Reading mouse…", systemImage: "computermouse")
      }
    case .ready:
      switch device {
      case .keyboard(let profile):
        Label("Connected — profile \(profile.rawValue + 1)", systemImage: "keyboard")
      case .mouse(let profile):
        if let profile {
          Label("Model D — profile \(profile)", systemImage: "computermouse")
        }
      }
    case .failed(let message):
      HStack {
        Label(message, systemImage: "exclamationmark.triangle")
        Spacer()
        Button("Try Again", action: onRetry)
      }
    }
  }

  private func requestPermission() {
    if InputMonitoringAccess.request() {
      onRetry()
    } else if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
      NSWorkspace.shared.open(url)
    }
  }
}
