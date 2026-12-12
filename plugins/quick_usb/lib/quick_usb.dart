import 'dart:typed_data';

import 'src/common.dart';
import 'src/quick_usb_platform_interface.dart';

export 'src/common.dart';
export 'src/quick_usb_android.dart';
export 'src/quick_usb_driverkit.dart';

QuickUsbPlatform get _platform => QuickUsbPlatform.instance;

class QuickUsb {
  static Future<bool> init() => _platform.init();

  static Future<void> exit() => _platform.exit();

  static Future<List<UsbDevice>> getDeviceList() => _platform.getDeviceList();

  static Stream<UsbConnectionEvent> get deviceConnectionEvents =>
      _platform.deviceConnectionEvents;

  /// [requestPermission] If true, Android will ask permission for each USB
  /// device if required. Only required to retrieve the serial number.
  static Future<List<UsbDeviceDescription>> getDevicesWithDescription({
    bool requestPermission = true,
  }) =>
      _platform.getDevicesWithDescription(requestPermission: requestPermission);

  /// [requestPermission] If true, Android will ask permission for the USB device
  /// if required. Only required to retrieve the serial number.
  static Future<UsbDeviceDescription> getDeviceDescription(
    UsbDevice usbDevice, {
    bool requestPermission = true,
  }) =>
      _platform.getDeviceDescription(
        usbDevice,
        requestPermission: requestPermission,
      );

  static Future<bool> hasPermission(UsbDevice usbDevice) =>
      _platform.hasPermission(usbDevice);

  static Future<bool> requestPermission(UsbDevice usbDevice) =>
      _platform.requestPermission(usbDevice);

  static Future<bool> openDevice(UsbDevice usbDevice) =>
      _platform.openDevice(usbDevice);

  static Future<void> closeDevice() => _platform.closeDevice();

  static Future<UsbConfiguration> getConfiguration(int index) =>
      _platform.getConfiguration(index);

  static Future<bool> setConfiguration(UsbConfiguration config) =>
      _platform.setConfiguration(config);

  static Future<bool> detachKernelDriver(UsbInterface intf) =>
      _platform.detachKernelDriver(intf);

  static Future<bool> claimInterface(UsbInterface intf) =>
      _platform.claimInterface(intf);

  static Future<bool> releaseInterface(UsbInterface intf) =>
      _platform.releaseInterface(intf);

  static Future<Uint8List> bulkTransferIn(UsbEndpoint endpoint, int maxLength,
          {int timeout = 1000}) =>
      _platform.bulkTransferIn(endpoint, maxLength, timeout);

  static Future<int> bulkTransferOut(UsbEndpoint endpoint, Uint8List data,
          {int timeout = 1000}) =>
      _platform.bulkTransferOut(endpoint, data, timeout);

  static Future<void> setAutoDetachKernelDriver(bool enable) =>
      _platform.setAutoDetachKernelDriver(enable);

  /// Start a background bulk transfer read stream.
  ///
  /// On Android, this uses a dedicated native thread via EventChannel,
  /// completely avoiding UI thread blocking.
  ///
  /// Returns a broadcast [Stream<Uint8List>] of received USB packets.
  static Stream<Uint8List> bulkTransferInStream(
          UsbEndpoint endpoint, int maxLength,
          {int timeout = 50}) =>
      _platform.bulkTransferInStream(endpoint, maxLength, timeout: timeout);

  /// Stop the background bulk transfer read stream.
  static Future<void> stopBulkTransferInStream() =>
      _platform.stopBulkTransferInStream();
}
