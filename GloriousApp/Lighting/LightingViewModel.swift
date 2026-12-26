import AppKit
import GloriousKit
import Observation

@MainActor
@Observable
final class LightingViewModel {
  enum Status: Equatable {
    case needsPermission
    case disconnected
    case loading
    case ready
    case failed(String)
  }

  private(set) var status: Status = .disconnected
  /// The profile being edited: the one active on the keyboard when it was last read.
  private(set) var profile: KeyboardProfile = .first

  /// Edits are written to the keyboard as they happen.
  var settings = LightingSettings(
    mode: .fixed,
    brightness: LightingSettings.brightnessRange.upperBound,
    speed: .fast,
    direction: .right,
    rainbow: false,
    color: LightingColor(red: 255, green: 255, blue: 255)
  ) {
    didSet {
      guard settings != oldValue, !isApplyingDeviceState, status == .ready else { return }
      scheduleWrite()
    }
  }

  @ObservationIgnored private let transport: HIDKeyboardTransport
  @ObservationIgnored private let controller: KeyboardController
  @ObservationIgnored private var isApplyingDeviceState = false
  @ObservationIgnored private var hasPendingWrite = false
  @ObservationIgnored private var writeTask: Task<Void, Never>?

  init() {
    transport = HIDKeyboardTransport()
    controller = KeyboardController(transport: transport)
  }

  func start() {
    transport.onConnectionChange = { [weak self] _ in
      self?.refresh()
    }
    refresh()
  }

  /// Re-evaluates permission and connection, then loads the keyboard's current lighting.
  func refresh() {
    guard InputMonitoringAccess.current == .granted else {
      status = .needsPermission
      return
    }
    guard transport.isConnected else {
      status = .disconnected
      return
    }
    status = .loading
    Task { await load() }
  }

  /// Shows the system prompt the first time, and opens the Input Monitoring pane so the grant can be made.
  func requestPermission() {
    if InputMonitoringAccess.request() {
      retryAfterPermissionChange()
    } else if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
      NSWorkspace.shared.open(url)
    }
  }

  func retryAfterPermissionChange() {
    transport.reopen()
    refresh()
  }

  private func load() async {
    do {
      let activeProfile = try await controller.readActiveProfile()
      let deviceSettings = try await controller.readLighting(profile: activeProfile)
      profile = activeProfile
      isApplyingDeviceState = true
      settings = deviceSettings
      isApplyingDeviceState = false
      status = .ready
    } catch KeyboardError.notPermitted {
      status = .needsPermission
    } catch {
      status = .failed(error.localizedDescription)
    }
  }

  /// Writes the latest settings, collapsing edits made while a write is in flight into one more write.
  private func scheduleWrite() {
    hasPendingWrite = true
    guard writeTask == nil else { return }
    writeTask = Task {
      defer { writeTask = nil }
      while hasPendingWrite {
        hasPendingWrite = false
        do {
          try await controller.writeLighting(settings, profile: profile)
        } catch {
          hasPendingWrite = false
          status = .failed(error.localizedDescription)
        }
      }
    }
  }
}
