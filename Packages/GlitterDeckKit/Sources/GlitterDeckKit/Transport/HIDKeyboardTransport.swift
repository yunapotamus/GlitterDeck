import Foundation
import IOKit.hid

/// Talks to the keyboard's vendor-defined HID collection through IOKit.
///
/// The manager is scheduled on the main run loop, so every IOKit callback arrives on the main
/// thread and all state stays on the main actor. Call `invalidate()` before releasing an instance:
/// the callbacks hold an unretained pointer to it.
@MainActor
public final class HIDKeyboardTransport: KeyboardTransport {
  private static let vendorID = 0x0C45
  private static let productID = 0x652F
  private static let usagePage = 0xFF1C
  private static let usage = 0x92
  private static let replyTimeout: Duration = .seconds(1)

  // IOKit's `iokit_common_err` codes are macros Swift does not import.
  private static let notPermitted = IOReturn(bitPattern: 0xE000_02E2)
  private static let notOpen = IOReturn(bitPattern: 0xE000_02CD)

  /// Called on the main actor whenever the keyboard is attached or detached.
  public var onConnectionChange: ((Bool) -> Void)?

  public private(set) var isConnected = false

  private let manager: IOHIDManager
  private var device: IOHIDDevice?
  private var openResult: IOReturn = kIOReturnSuccess
  private var pendingReply: CheckedContinuation<[UInt8], any Error>?
  private var timeoutTask: Task<Void, Never>?

  public init() {
    manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    let matching: [String: Any] = [
      kIOHIDVendorIDKey: Self.vendorID,
      kIOHIDProductIDKey: Self.productID,
      kIOHIDDeviceUsagePageKey: Self.usagePage,
      kIOHIDDeviceUsageKey: Self.usage,
    ]
    IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

    let context = Unmanaged.passUnretained(self).toOpaque()
    IOHIDManagerRegisterDeviceMatchingCallback(
      manager,
      { context, _, _, device in
        guard let context else { return }
        MainActor.assumeIsolated {
          Unmanaged<HIDKeyboardTransport>.fromOpaque(context).takeUnretainedValue().deviceAttached(device)
        }
      },
      context
    )
    IOHIDManagerRegisterDeviceRemovalCallback(
      manager,
      { context, _, _, device in
        guard let context else { return }
        MainActor.assumeIsolated {
          Unmanaged<HIDKeyboardTransport>.fromOpaque(context).takeUnretainedValue().deviceDetached(device)
        }
      },
      context
    )
    IOHIDManagerRegisterInputReportCallback(
      manager,
      { context, _, _, _, reportID, report, length in
        guard let context, reportID == UInt32(KeyboardConfigPacket.reportID) else { return }
        let bytes = Array(UnsafeBufferPointer(start: report, count: length))
        MainActor.assumeIsolated {
          Unmanaged<HIDKeyboardTransport>.fromOpaque(context).takeUnretainedValue().replyReceived(bytes)
        }
      },
      context
    )
    IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
  }

  /// Closes and reopens the manager, picking up an Input Monitoring grant made since `init`.
  public func reopen() {
    IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
  }

  /// Stops all callbacks and fails any exchange still waiting for a reply.
  public func invalidate() {
    finishPending(with: .failure(KeyboardError.notConnected))
    IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    device = nil
    isConnected = false
  }

  public func exchange(_ packet: KeyboardConfigPacket) async throws -> [UInt8] {
    guard let device else { throw KeyboardError.notConnected }
    guard openResult != Self.notPermitted else { throw KeyboardError.notPermitted }
    guard pendingReply == nil else { throw KeyboardError.busy }

    let result = packet.bytes.withUnsafeBufferPointer { buffer in
      IOHIDDeviceSetReport(
        device,
        kIOHIDReportTypeOutput,
        CFIndex(KeyboardConfigPacket.reportID),
        buffer.baseAddress!,
        buffer.count
      )
    }
    if result != kIOReturnSuccess {
      // With the manager refused at open, the device reports "not open" rather than "not permitted".
      let refused = result == Self.notPermitted || (result == Self.notOpen && openResult != kIOReturnSuccess)
      throw refused ? KeyboardError.notPermitted : KeyboardError.io(result)
    }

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

  private func replyReceived(_ bytes: [UInt8]) {
    finishPending(with: .success(bytes))
  }

  private func finishPending(with result: Result<[UInt8], any Error>) {
    timeoutTask?.cancel()
    timeoutTask = nil
    guard let continuation = pendingReply else { return }
    pendingReply = nil
    continuation.resume(with: result)
  }
}
