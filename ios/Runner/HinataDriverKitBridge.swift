import Darwin
import Flutter
import Foundation
import UIKit

final class HinataDriverKitBridge: NSObject {
  static let methodChannelName = "hinata_driverkit_hid"
  static let connectionEventChannelName = "hinata_driverkit_hid/connection"
  static let inputEventChannelName = "hinata_driverkit_hid/input"

  private let methodChannel: FlutterMethodChannel
  private let connectionChannel: FlutterEventChannel
  private let inputChannel: FlutterEventChannel

  private let connectionStreamHandler = StreamHandlerBox()
  private let inputStreamHandler = StreamHandlerBox()

  private var client: OpaquePointer?
  private var lastLoggedDeviceCount: Int = -1
  private let ioQueue = DispatchQueue(label: "moe.neri.hinatago.driverkit.bridge")

  init(messenger: FlutterBinaryMessenger) {
    methodChannel = FlutterMethodChannel(
      name: Self.methodChannelName,
      binaryMessenger: messenger
    )
    connectionChannel = FlutterEventChannel(
      name: Self.connectionEventChannelName,
      binaryMessenger: messenger
    )
    inputChannel = FlutterEventChannel(
      name: Self.inputEventChannelName,
      binaryMessenger: messenger
    )
    super.init()

    connectionChannel.setStreamHandler(connectionStreamHandler)
    inputChannel.setStreamHandler(inputStreamHandler)

    let supported = Self.isDriverKitSupportedHardwareAndBuild()
    NSLog("[HinataDriverKitBridge] init supported=%d", supported ? 1 : 0)
    if supported {
      let context = Unmanaged.passUnretained(self).toOpaque()
      client = HinataIOKitClientCreate(
        context,
        Self.handleDeviceEvent,
        Self.handleInputReport
      )
      NSLog("[HinataDriverKitBridge] IOKitClientCreate=%d", client != nil ? 1 : 0)
    }

    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }
  }

  deinit {
    methodChannel.setMethodCallHandler(nil)
    connectionChannel.setStreamHandler(nil)
    inputChannel.setStreamHandler(nil)
    if let client {
      HinataIOKitClientDestroy(client)
    }
  }

  /// DriverKit on iOS/iPadOS requires:
  /// 1. Physical device (not Simulator)
  /// 2. iPadOS on Apple Silicon M-series iPad (>= 8 physical CPU cores & >= 7 GB RAM)
  /// 3. Host build compiled with DriverKit entitlements enabled (`HINATA_DRIVERKIT_ENABLED`)
  private static func isDriverKitSupportedHardwareAndBuild() -> Bool {
    #if targetEnvironment(simulator)
      NSLog("[HinataDriverKitBridge] simulator -> false")
      return false
    #elseif HINATA_DRIVERKIT_ENABLED
      let idiom = UIDevice.current.userInterfaceIdiom
      guard idiom == .pad else {
        NSLog("[HinataDriverKitBridge] idiom=%ld != pad -> false", idiom.rawValue)
        return false
      }
      var physicalCpu: Int32 = 0
      var cpuSize = MemoryLayout<Int32>.size
      let cpuStatus = sysctlbyname("hw.physicalcpu", &physicalCpu, &cpuSize, nil, 0)
      let memoryBytes = ProcessInfo.processInfo.physicalMemory
      NSLog(
        "[HinataDriverKitBridge] cpuStatus=%d physicalCpu=%d physicalMemory=%llu",
        cpuStatus,
        physicalCpu,
        memoryBytes
      )
      return cpuStatus == 0 && physicalCpu >= 8 && memoryBytes >= 7_000_000_000
    #else
      NSLog("[HinataDriverKitBridge] HINATA_DRIVERKIT_ENABLED not defined -> false")
      return false
    #endif
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isAvailable":
      result(client != nil)

    case "getDevices":
      guard let client else {
        result([])
        return
      }
      ioQueue.async {
        var entries = [HinataIOKitDeviceEntry](
          repeating: HinataIOKitDeviceEntry(),
          count: 16
        )
        let count = entries.withUnsafeMutableBufferPointer { buffer in
          HinataIOKitClientCopyDevices(client, buffer.baseAddress, buffer.count)
        }
        let payload = entries.prefix(count).map { Self.serializeDevice($0) }
        if count != self.lastLoggedDeviceCount {
          self.lastLoggedDeviceCount = count
          NSLog("[HinataDriverKitBridge] getDevices count=%d payload=%@", count, payload.description)
        }
        DispatchQueue.main.async {
          result(payload)
        }
      }

    case "open":
      guard let client else {
        result(
          FlutterError(
            code: "UNAVAILABLE",
            message: "DriverKit USB transport is unavailable on this device.",
            details: nil
          )
        )
        return
      }
      guard
        let args = call.arguments as? [String: Any],
        let idString = args["id"] as? String,
        let registryId = UInt64(idString, radix: 16)
      else {
        result(
          FlutterError(
            code: "INVALID_ARGS",
            message: "Missing or invalid device id.",
            details: nil
          )
        )
        return
      }
      let startStream = args["startStream"] as? Bool ?? true
      ioQueue.async {
        var info = HinataIOKitDeviceEntry()
        let status = HinataIOKitClientOpen(client, registryId, startStream, &info)
        DispatchQueue.main.async {
          if status == 0 {
            NSLog(
              "[HinataDriverKitBridge] open succeeded registryId=%@ stream=%d vid=0x%04x pid=0x%04x class=0x%02x",
              idString,
              startStream ? 1 : 0,
              info.vendorId,
              info.productId,
              info.interfaceClass
            )
            result(Self.serializeDevice(info))
          } else {
            NSLog("[HinataDriverKitBridge] open failed registryId=%@ status=0x%08X", idString, UInt32(bitPattern: status))
            result(
              FlutterError(
                code: "OPEN_FAILED",
                message: String(format: "IOServiceOpen failed with 0x%08X", UInt32(bitPattern: status)),
                details: Int(status)
              )
            )
          }
        }
      }

    case "close":
      guard let client else {
        result(nil)
        return
      }
      let args = call.arguments as? [String: Any]
      let idString = args?["id"] as? String
      let registryId = idString.flatMap { UInt64($0, radix: 16) } ?? 0
      ioQueue.async {
        NSLog("[HinataDriverKitBridge] close registryId=%@", idString ?? "<any>")
        HinataIOKitClientCloseDevice(client, registryId)
        DispatchQueue.main.async {
          result(nil)
        }
      }

    case "sendReport":
      guard let client else {
        result(
          FlutterError(
            code: "UNAVAILABLE",
            message: "DriverKit USB transport is unavailable on this device.",
            details: nil
          )
        )
        return
      }
      guard
        let args = call.arguments as? [String: Any],
        let typedData = args["data"] as? FlutterStandardTypedData
      else {
        result(
          FlutterError(
            code: "INVALID_ARGS",
            message: "Missing report data.",
            details: nil
          )
        )
        return
      }
      let data = typedData.data
      ioQueue.async {
        let status: Int32 = data.withUnsafeBytes { rawBuffer in
          guard let baseAddress = rawBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self) else {
            return -1
          }
          return HinataIOKitClientSendReport(client, baseAddress, UInt32(data.count))
        }
        DispatchQueue.main.async {
          if status == 0 {
            if let head = data.first, head >= 0xA0 || (head == 0x01 && data.count >= 2 && data[1] == 0xF0) {
              NSLog("[HinataDriverKitBridge] sendReport ok len=%d head=0x%02x", data.count, head)
            }
            result(nil)
          } else {
            NSLog("[HinataDriverKitBridge] sendReport failed len=%d status=0x%08X", data.count, UInt32(bitPattern: status))
            result(
              FlutterError(
                code: "SEND_FAILED",
                message: String(format: "SendReport failed with 0x%08X", UInt32(bitPattern: status)),
                details: Int(status)
              )
            )
          }
        }
      }

    case "transferIn":
      guard let client else {
        result(
          FlutterError(
            code: "UNAVAILABLE",
            message: "DriverKit USB transport is unavailable on this device.",
            details: nil
          )
        )
        return
      }
      let args = call.arguments as? [String: Any]
      let maxLength = max(1, min(args?["maxLength"] as? Int ?? 64, 120))
      ioQueue.async {
        var buffer = [UInt8](repeating: 0, count: maxLength)
        var transferred: UInt32 = 0
        let status = buffer.withUnsafeMutableBufferPointer { raw in
          HinataIOKitClientTransferIn(client, raw.baseAddress, UInt32(maxLength), &transferred)
        }
        DispatchQueue.main.async {
          if status == 0 {
            let data = Data(buffer.prefix(Int(transferred)))
            NSLog("[HinataDriverKitBridge] transferIn ok len=%u", transferred)
            result(FlutterStandardTypedData(bytes: data))
          } else {
            NSLog("[HinataDriverKitBridge] transferIn failed status=0x%08X", UInt32(bitPattern: status))
            result(
              FlutterError(
                code: "TRANSFER_IN_FAILED",
                message: String(format: "TransferIn failed with 0x%08X", UInt32(bitPattern: status)),
                details: Int(status)
              )
            )
          }
        }
      }

    case "openDriverSettings":
      DispatchQueue.main.async {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { success in
          result(success)
        }
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func serializeDevice(_ entry: HinataIOKitDeviceEntry) -> [String: Any] {
    var nameTuple = entry.productName
    let nameCapacity = MemoryLayout.size(ofValue: nameTuple)
    let productName = withUnsafePointer(to: &nameTuple) { ptr in
      ptr.withMemoryRebound(to: CChar.self, capacity: nameCapacity) {
        String(cString: $0)
      }
    }
    return [
      "id": String(entry.registryId, radix: 16),
      "vendorId": Int(entry.vendorId),
      "productId": Int(entry.productId),
      "interfaceClass": Int(entry.interfaceClass),
      "productName": productName,
    ]
  }

  private static let handleDeviceEvent: HinataIOKitDeviceEventCallback = {
    context, attached, devicePtr in
    guard let context, let devicePtr else { return }
    let bridge = Unmanaged<HinataDriverKitBridge>.fromOpaque(context).takeUnretainedValue()
    let deviceMap = HinataDriverKitBridge.serializeDevice(devicePtr.pointee)
    NSLog(
      "[HinataDriverKitBridge] deviceEvent attached=%d id=%@ vid=%@ pid=%@",
      attached ? 1 : 0,
      String(describing: deviceMap["id"] ?? ""),
      String(describing: deviceMap["vendorId"] ?? ""),
      String(describing: deviceMap["productId"] ?? "")
    )
    let event: [String: Any] = [
      "type": attached ? "attached" : "detached",
      "device": deviceMap,
    ]
    DispatchQueue.main.async {
      bridge.connectionStreamHandler.send(event)
    }
  }

  private static let handleInputReport: HinataIOKitInputReportCallback = {
    context, registryId, bytesPtr, length in
    guard let context, let bytesPtr, length > 0 else { return }
    let bridge = Unmanaged<HinataDriverKitBridge>.fromOpaque(context).takeUnretainedValue()
    let data = Data(bytes: bytesPtr, count: Int(length))
    let event: [String: Any] = [
      "deviceId": String(registryId, radix: 16),
      "data": FlutterStandardTypedData(bytes: data),
    ]
    DispatchQueue.main.async {
      bridge.inputStreamHandler.send(event)
    }
  }
}

private final class StreamHandlerBox: NSObject, FlutterStreamHandler {
  private var sink: FlutterEventSink?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  func send(_ value: Any) {
    sink?(value)
  }
}
