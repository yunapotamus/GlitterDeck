import Foundation

public enum KeyboardError: Error, Equatable, Sendable {
  /// No matching keyboard is attached.
  case notConnected
  /// macOS refused access; the app needs the Input Monitoring permission.
  case notPermitted
  /// An exchange was started while another was still waiting for its reply.
  case busy
  /// The keyboard did not reply in time.
  case timeout
  /// The keyboard's reply could not be interpreted.
  case unexpectedReply
  /// IOKit reported an error; the associated value is the `IOReturn` code.
  case io(Int32)
}

extension KeyboardError: LocalizedError {
  public var errorDescription: String? {
    switch self {
    case .notConnected: "The keyboard is not connected."
    case .notPermitted: "macOS has not granted Input Monitoring access."
    case .busy: "The keyboard is busy."
    case .timeout: "The keyboard did not respond."
    case .unexpectedReply: "The keyboard sent a reply that could not be read."
    case .io(let code): "The keyboard reported an I/O error (0x\(String(UInt32(bitPattern: code), radix: 16)))."
    }
  }
}
