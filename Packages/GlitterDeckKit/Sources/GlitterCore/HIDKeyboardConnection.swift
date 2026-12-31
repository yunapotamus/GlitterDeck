import Foundation
import IOKit.hid

/// A single keyboard configuration collection, scheduled on the main run loop.
/// Both supported keyboards use 64-byte output reports. Only vendor replies are accepted.
@MainActor
package final class HIDKeyboardConnection {
  private let reportID: UInt8
  private let replyCommand: UInt8?
  private static let replyTimeout: Duration = .seconds(1)

  // IOKit's `iokit_common_err` codes are macros Swift does not import.
  private static let notPermitted = IOReturn(bitPattern: 0xE000_02E2)
  private static let notOpen = IOReturn(bitPattern: 0xE000_02CD)

  /// Called on the main actor whenever the keyboard is attached or detached.
  package var onConnectionChange: ((Bool) -> Void)?

  package private(set) var isConnected = false

  private let manager: IOHIDManager
  private var device: IOHIDDevice?
  private var openResult: IOReturn = kIOReturnSuccess
  private var pendingReply: CheckedContinuation<[UInt8], any Error>?
  private var timeoutTask: Task<Void, Never>?

  package init(
    vendorID: Int,
    productID: Int,
    usagePage: Int,
    usage: Int,
    reportID: UInt8,
    replyCommand: UInt8? = nil
  ) {
    precondition(usagePage >= 0xFF00)
    self.reportID = reportID
    self.replyCommand = replyCommand
    manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
    var matching: [String: Int] = [
      kIOHIDVendorIDKey: vendorID,
      kIOHIDProductIDKey: productID,
      kIOHIDDeviceUsagePageKey: usagePage,
      kIOHIDDeviceUsageKey: usage,
    ]
    if reportID == 0 {
      matching[kIOHIDMaxOutputReportSizeKey] = 64
      matching[kIOHIDMaxInputReportSizeKey] = 64
    }
    IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

    let context = Unmanaged.passUnretained(self).toOpaque()
    IOHIDManagerRegisterDeviceMatchingCallback(
      manager,
      { context, _, _, device in
        guard let context else { return }
        MainActor.assumeIsolated {
          Unmanaged<HIDKeyboardConnection>.fromOpaque(context).takeUnretainedValue().deviceAttached(device)
        }
      },
      context
    )
    IOHIDManagerRegisterDeviceRemovalCallback(
      manager,
      { context, _, _, device in
        guard let context else { return }
        MainActor.assumeIsolated {
          Unmanaged<HIDKeyboardConnection>.fromOpaque(context).takeUnretainedValue().deviceDetached(device)
        }
      },
      context
    )
    IOHIDManagerRegisterInputReportCallback(
      manager,
      { context, _, _, _, reportID, report, length in
        guard let context, length > 0 else { return }
        MainActor.assumeIsolated {
          let connection = Unmanaged<HIDKeyboardConnection>.fromOpaque(context).takeUnretainedValue()
          guard reportID == UInt32(connection.reportID), connection.pendingReply != nil else { return }
          if let command = connection.replyCommand, report[0] != command { return }
          connection.finishPending(with: .success(Array(UnsafeBufferPointer(start: report, count: length))))
        }
      },
      context
    )
    IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    openResult = IOHIDManagerOpen(manager, 0)
    if let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>, let device = devices.first {
      deviceAttached(device)
    }
  }

  isolated deinit {
    invalidate()
  }

  /// Closes and reopens the manager, picking up an Input Monitoring grant made since `init`.
  package func reopen() {
    finishPending(with: .failure(KeyboardError.notConnected))
    IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
  }

  /// Stops all callbacks and fails any exchange still waiting for a reply.
  package func invalidate() {
    finishPending(with: .failure(KeyboardError.notConnected))
    IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    device = nil
    isConnected = false
  }

  package func send(_ bytes: [UInt8]) throws {
    guard bytes.count == 64 else { throw KeyboardError.unexpectedReply }
    guard let device else { throw KeyboardError.notConnected }
    guard openResult != Self.notPermitted else { throw KeyboardError.notPermitted }
    guard pendingReply == nil else { throw KeyboardError.busy }

    let result = bytes.withUnsafeBufferPointer { buffer in
      IOHIDDeviceSetReport(
        device,
        kIOHIDReportTypeOutput,
        CFIndex(reportID),
        buffer.baseAddress!,
        buffer.count
      )
    }
    if result != kIOReturnSuccess {
      // With the manager refused at open, the device reports "not open" rather than "not permitted".
      let refused = result == Self.notPermitted || (result == Self.notOpen && openResult != kIOReturnSuccess)
      throw refused ? KeyboardError.notPermitted : KeyboardError.io(result)
    }
  }

  package func exchange(_ bytes: [UInt8]) async throws -> [UInt8] {
    try send(bytes)
    // The reply is delivered through the main run loop, which cannot run before this method
    // suspends, so installing the continuation after sending does not race with it.
    return try await withCheckedThrowingContinuation { continuation in
      pendingReply = continuation
      timeoutTask = Task { [weak self] in
        try? await Task.sleep(for: Self.replyTimeout)
        guard !Task.isCancelled else { return }
        self?.finishPending(with: .failure(KeyboardError.timeout))
      }
    }
  }

  private func deviceAttached(_ device: IOHIDDevice) {
    guard self.device == nil else { return }
    self.device = device
    isConnected = true
    onConnectionChange?(true)
  }

  private func deviceDetached(_ device: IOHIDDevice) {
    guard device == self.device else { return }
    self.device = nil
    isConnected = false
    finishPending(with: .failure(KeyboardError.notConnected))
    onConnectionChange?(false)
  }

  private func finishPending(with result: Result<[UInt8], any Error>) {
    timeoutTask?.cancel()
    timeoutTask = nil
    guard let continuation = pendingReply else { return }
    pendingReply = nil
    continuation.resume(with: result)
  }
}
