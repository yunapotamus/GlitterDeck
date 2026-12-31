import GlitterCore
import GloriousKit
import Observation

@MainActor
@Observable
final class MouseLightingViewModel {
  private(set) var status: LightingStatus = .disconnected
  private(set) var editor: MouseLightingEditor?
  var isConnected: Bool { monitor.controller != nil }

  @ObservationIgnored private let monitor = HIDMouseMonitor()
  @ObservationIgnored private var loadTask: Task<Void, Never>?

  func start() {
    monitor.onConnectionChange = { [weak self] in self?.refresh() }
    refresh()
  }

  func retry() {
    monitor.reopen()
    refresh()
  }

  private func refresh() {
    loadTask?.cancel()
    editor?.invalidate()
    editor = nil
    guard let controller = monitor.controller else {
      status = .disconnected
      return
    }
    guard InputMonitoringAccess.current == .granted else {
      status = .needsPermission
      return
    }
    status = .loading
    loadTask = Task { [weak self] in
      do {
        let settings = try await controller.readLighting()
        guard let self, !Task.isCancelled else { return }
        editor = MouseLightingEditor(settings: settings, controller: controller) { [weak self] error in
          self?.fail(error)
        }
        status = .ready
      } catch {
        guard let self, !Task.isCancelled else { return }
        fail(error)
      }
    }
  }

  private func fail(_ error: any Error) {
    editor = nil
    status = (error as? MouseError) == .notPermitted ? .needsPermission : .failed(error.localizedDescription)
  }
}
