import IOKit.hid

/// The Input Monitoring permission macOS requires before an app may open a keyboard's HID interface.
///
/// The lighting protocol runs on an interface that also carries key reports, so the permission
/// applies even though this package never reads keystrokes.
public enum InputMonitoringAccess: Sendable {
  case granted
  case denied
  /// The user has not been asked yet.
  case undetermined

  public static var current: InputMonitoringAccess {
    switch IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) {
    case kIOHIDAccessTypeGranted: .granted
    case kIOHIDAccessTypeDenied: .denied
    default: .undetermined
    }
  }

  /// Shows the system prompt if the user has not been asked yet. Returns whether access is granted.
  @discardableResult
  public static func request() -> Bool {
    IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
  }
}
