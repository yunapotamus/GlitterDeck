import Foundation
import IOKit.hid

/// Watches the Model D configuration interface. No pointer or key input callbacks are registered.
@MainActor
public final class HIDMouseMonitor {
  public private(set) var controller: MouseController?
  public var onConnectionChange: (() -> Void)?

  private let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
  private var device: IOHIDDevice?

  public init() {
    let matching: [String: Int] = [
      kIOHIDVendorIDKey: 0x258A,
      kIOHIDProductIDKey: 0x0033,
      kIOHIDDeviceUsagePageKey: 0xFF00,
      kIOHIDDeviceUsageKey: 1,
      kIOHIDMaxFeatureReportSizeKey: 520,
    ]
    IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)
    let context = Unmanaged.passUnretained(self).toOpaque()
    IOHIDManagerRegisterDeviceMatchingCallback(
      manager,
      { context, _, _, device in
        guard let context else { return }
        MainActor.assumeIsolated {
          let monitor = Unmanaged<HIDMouseMonitor>.fromOpaque(context).takeUnretainedValue()
          monitor.attach(device)
        }
      },
      context
    )
    IOHIDManagerRegisterDeviceRemovalCallback(
      manager,
      { context, _, _, device in
        guard let context else { return }
        MainActor.assumeIsolated {
          let monitor = Unmanaged<HIDMouseMonitor>.fromOpaque(context).takeUnretainedValue()
          guard device == monitor.device else { return }
          monitor.device = nil
          monitor.controller = nil
          monitor.onConnectionChange?()
        }
      },
      context
    )
    IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    IOHIDManagerOpen(manager, 0)
    // The matching callback can arrive after the app chooses its initial panel.
    if let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>, let device = devices.first {
      attach(device)
    }
  }

  public func reopen() {
    IOHIDManagerClose(manager, 0)
    IOHIDManagerOpen(manager, 0)
  }

  isolated deinit {
    IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    IOHIDManagerClose(manager, 0)
  }

  private func attach(_ device: IOHIDDevice) {
    guard self.device == nil else { return }
    self.device = device
    controller = MouseController(transport: HIDMouseTransport(device: device))
    onConnectionChange?()
  }
}
