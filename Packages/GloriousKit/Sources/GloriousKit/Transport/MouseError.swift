import Foundation

public enum MouseError: LocalizedError, Equatable {
  case notPermitted
  case unexpectedReply
  case settingsChanged
  case verificationFailed
  case io(Int32)

  public var errorDescription: String? {
    switch self {
    case .notPermitted: "macOS has not granted Input Monitoring access."
    case .unexpectedReply: "The mouse returned an unrecognized configuration."
    case .settingsChanged: "The mouse profile or lighting changed. Reload before editing again."
    case .verificationFailed: "The mouse did not confirm the lighting changes. Reload to check its settings."
    case .io(let code): "Mouse I/O error (0x\(String(UInt32(bitPattern: code), radix: 16)))."
    }
  }
}
