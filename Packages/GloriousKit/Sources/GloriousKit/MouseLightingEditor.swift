import Observation

/// Live lighting edits for a single mouse connection. A detached editor can still
/// be displayed by SwiftUI while its controls are being removed.
@MainActor
@Observable
public final class MouseLightingEditor {
  public var settings: MouseLightingSettings {
    get { draft }
    set {
      guard isActive, draft != newValue else { return }
      let discrete = newValue.mode != draft.mode || newValue.speed != draft.speed || newValue.movesUp != draft.movesUp
      saveAfter = discrete ? .now : .now + .milliseconds(120)
      draft = newValue
      if saveTask == nil {
        saveTask = Task { await saveChanges() }
      }
    }
  }

  private var draft: MouseLightingSettings
  private let controller: MouseController
  private let onError: (any Error) -> Void
  @ObservationIgnored private var isActive = true
  @ObservationIgnored private var saveAfter = ContinuousClock.now
  @ObservationIgnored private(set) var saveTask: Task<Void, Never>?

  public init(
    settings: MouseLightingSettings,
    controller: MouseController,
    onError: @escaping (any Error) -> Void
  ) {
    draft = settings
    self.controller = controller
    self.onError = onError
  }

  public func invalidate() {
    isActive = false
    saveTask?.cancel()
  }

  private func saveChanges() async {
    defer { saveTask = nil }
    do {
      while isActive, draft.hasChanges {
        // Wait for the end of a slider or color drag without canceling a write in progress.
        if saveAfter > .now {
          try await Task.sleep(until: saveAfter, clock: .continuous)
          continue
        }
        let sent = draft
        let confirmed = try await controller.writeLighting(sent)
        guard isActive else { return }
        draft = confirmed.includingEdits(from: sent, to: draft)
      }
    } catch {
      guard isActive else { return }
      isActive = false
      onError(error)
    }
  }
}
