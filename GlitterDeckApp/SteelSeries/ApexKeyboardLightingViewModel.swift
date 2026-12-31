import GlitterCore
import Observation
import SteelSeriesKit

@MainActor
@Observable
final class ApexKeyboardLightingViewModel {
  private(set) var status: LightingStatus = .disconnected
  var isConnected: Bool { controller.isConnected }

  // Keep bindings readable while a disconnected panel is being removed.
  var settings = ApexKeyboardLightingSettings(brightness: 0) {
    didSet {
      guard status == .ready, settings != oldValue else { return }
      pending?.cancel()
      if settings.mode != oldValue.mode {
        apply(settings)
      } else {
        // Coalesce changes while dragging a color picker or the brightness slider.
        pending = Task { [weak self, settings] in
          try? await Task.sleep(for: .milliseconds(60))
          guard !Task.isCancelled else { return }
          self?.apply(settings)
        }
      }
    }
  }

  @ObservationIgnored private let controller = ApexKeyboardController()
  @ObservationIgnored private var pending: Task<Void, Never>?

  func start() {
    controller.onConnectionChange = { [weak self] _ in self?.refresh() }
    refresh()
  }

  func retry() {
    controller.reopen()
    refresh()
  }

  private func refresh() {
    pending?.cancel()
    status = isConnected ? .loading : .disconnected
    guard isConnected else { return }
    pending = Task { [weak self, controller] in
      guard !Task.isCancelled else { return }
      do {
        let loaded = try await controller.load()
        guard !Task.isCancelled else { return }
        self?.settings = loaded
        self?.status = .ready
      } catch {
        guard !Task.isCancelled else { return }
        self?.fail(error)
      }
    }
  }

  private func apply(_ settings: ApexKeyboardLightingSettings) {
    do {
      try controller.apply(settings)
    } catch {
      fail(error)
    }
  }

  private func fail(_ error: any Error) {
    status = (error as? KeyboardError) == .notPermitted ? .needsPermission : .failed(error.localizedDescription)
  }
}
