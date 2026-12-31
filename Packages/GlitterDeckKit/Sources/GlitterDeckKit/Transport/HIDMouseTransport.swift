import Foundation
import IOKit.hid

protocol MouseTransport {
  func setFeature(_ bytes: [UInt8]) throws
  func getFeature(id: UInt8, length: Int) throws -> [UInt8]
}

/// The manager owns attachment and removal on the main thread. Only the per-device
/// MouseController actor performs feature transfers on this retained IOKit handle.
struct HIDMouseTransport: MouseTransport, @unchecked Sendable {
  let device: IOHIDDevice

  func setFeature(_ bytes: [UInt8]) throws {
    let result = IOHIDDeviceSetReport(device, kIOHIDReportTypeFeature, Int(bytes[0]), bytes, bytes.count)
    try check(result)
  }

  func getFeature(id: UInt8, length: Int) throws -> [UInt8] {
    var bytes = [UInt8](repeating: 0, count: length)
    bytes[0] = id
    var count = length
    try check(IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, Int(id), &bytes, &count))
    guard (1 ... length).contains(count) else { throw MouseError.unexpectedReply }
    return Array(bytes.prefix(count))
  }

  private func check(_ result: IOReturn) throws {
    switch UInt32(bitPattern: result) {
    case 0: return
    case 0xE000_02E2: throw MouseError.notPermitted
    default: throw MouseError.io(result)
    }
  }
}
