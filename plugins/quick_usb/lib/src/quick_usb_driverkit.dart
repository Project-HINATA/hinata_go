import 'dart:async';

import 'package:flutter/services.dart';
import 'package:quick_usb/src/common.dart';
import 'package:quick_usb/src/quick_usb_platform_interface.dart';

/// iPadOS DriverKit-backed implementation of [QuickUsbPlatform].
///
/// Delegates to the host app's `hinata_driverkit_hid` channel so both raw
/// bootloader flashing (WCH CH55x VID 0x4348 / PID 0x55E0) and generic USB
/// callers work on M-series iPads without duplicating native plumbing.
class QuickUsbDriverKit extends QuickUsbPlatform {
  QuickUsbDriverKit({
    MethodChannel? methodChannel,
    EventChannel? connectionChannel,
    EventChannel? inputChannel,
    Duration bootloaderWaitTimeout = const Duration(seconds: 6),
  })  : _methodChannel =
            methodChannel ?? const MethodChannel('hinata_driverkit_hid'),
        _connectionChannel = connectionChannel ??
            const EventChannel('hinata_driverkit_hid/connection'),
        _inputChannel =
            inputChannel ?? const EventChannel('hinata_driverkit_hid/input'),
        _bootloaderWaitTimeout = bootloaderWaitTimeout;

  static void registerWith() {
    QuickUsbPlatform.instance = QuickUsbDriverKit();
  }

  static const int _bootloaderVendorId = 0x4348;

  final MethodChannel _methodChannel;
  final EventChannel _connectionChannel;
  final EventChannel _inputChannel;
  final Duration _bootloaderWaitTimeout;

  final Map<String, Map<dynamic, dynamic>> _deviceMetadata = {};
  String? _openDeviceId;
  int _openInterfaceClass = 0x03;

  @override
  Future<bool> init() async {
    try {
      return await _methodChannel.invokeMethod<bool>('isAvailable') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> exit() async {
    await closeDevice();
  }

  @override
  Future<List<UsbDevice>> getDeviceList() async {
    try {
      final deadline = DateTime.now().add(_bootloaderWaitTimeout);
      while (true) {
        final rawList = await _methodChannel.invokeListMethod<dynamic>(
          'getDevices',
        );
        final devices = _parseDevices(rawList);
        // CH55x reboot into 0x4348:0x55E0 + DriverKit dext startup can take
        // more than the caller's fixed 2s post-reboot delay on iPadOS.
        if (devices.any((d) => d.vendorId == _bootloaderVendorId) ||
            DateTime.now().isAfter(deadline)) {
          return devices;
        }
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    } on MissingPluginException {
      return const [];
    }
  }

  List<UsbDevice> _parseDevices(List<dynamic>? rawList) {
    if (rawList == null) return const [];
    _deviceMetadata.clear();
    final devices = <UsbDevice>[];
    for (final item in rawList) {
      if (item is! Map) continue;
      final id = item['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      _deviceMetadata[id] = item;
      devices.add(
        UsbDevice(
          identifier: id,
          vendorId: (item['vendorId'] as num?)?.toInt() ?? 0,
          productId: (item['productId'] as num?)?.toInt() ?? 0,
          configurationCount: 1,
        ),
      );
    }
    return devices;
  }

  @override
  Stream<UsbConnectionEvent> get deviceConnectionEvents =>
      _connectionChannel.receiveBroadcastStream().map((dynamic raw) {
        final map = raw as Map<dynamic, dynamic>;
        final type = map['type'] == 'attached'
            ? UsbConnectionEventType.attached
            : UsbConnectionEventType.detached;
        final dev = map['device'] as Map<dynamic, dynamic>;
        final id = dev['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          _deviceMetadata[id] = dev;
        }
        return UsbConnectionEvent(
          type: type,
          device: UsbDevice(
            identifier: id,
            vendorId: (dev['vendorId'] as num?)?.toInt() ?? 0,
            productId: (dev['productId'] as num?)?.toInt() ?? 0,
            configurationCount: 1,
          ),
        );
      });

  @override
  Future<List<UsbDeviceDescription>> getDevicesWithDescription({
    bool requestPermission = true,
  }) async {
    final devices = await getDeviceList();
    return [
      for (final d in devices)
        await getDeviceDescription(d, requestPermission: requestPermission),
    ];
  }

  @override
  Future<UsbDeviceDescription> getDeviceDescription(
    UsbDevice usbDevice, {
    bool requestPermission = true,
  }) async {
    final meta = _deviceMetadata[usbDevice.identifier];
    return UsbDeviceDescription(
      device: usbDevice,
      manufacturer: null,
      product: meta?['productName']?.toString(),
      serialNumber: null,
    );
  }

  @override
  Future<bool> hasPermission(UsbDevice usbDevice) async => true;

  @override
  Future<bool> requestPermission(UsbDevice usbDevice) async => true;

  @override
  Future<bool> openDevice(UsbDevice usbDevice) async {
    final meta = _deviceMetadata[usbDevice.identifier];
    final interfaceClass = (meta?['interfaceClass'] as num?)?.toInt() ?? 0x03;
    final info = await _methodChannel.invokeMapMethod<String, dynamic>('open', {
      'id': usbDevice.identifier,
      'startStream': false,
    });
    _openDeviceId = usbDevice.identifier;
    _openInterfaceClass =
        (info?['interfaceClass'] as num?)?.toInt() ?? interfaceClass;
    return true;
  }

  @override
  Future<void> closeDevice() async {
    final closingId = _openDeviceId;
    _openDeviceId = null;
    await _methodChannel.invokeMethod<void>(
      'close',
      closingId == null ? null : {'id': closingId},
    );
  }

  @override
  Future<UsbConfiguration> getConfiguration(int index) async {
    return UsbConfiguration(
      id: 1,
      index: index,
      interfaces: [
        UsbInterface(
          id: 0,
          alternateSetting: 0,
          interfaceClass: _openInterfaceClass,
          interfaceSubclass: 0,
          interfaceProtocol: 0,
          endpoints: [
            UsbEndpoint(
              endpointNumber: 2,
              direction: UsbEndpoint.DIRECTION_IN,
              type: 0x02,
              maxPacketSize: 64,
            ),
            UsbEndpoint(
              endpointNumber: 2,
              direction: UsbEndpoint.DIRECTION_OUT,
              type: 0x02,
              maxPacketSize: 64,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Future<bool> setConfiguration(UsbConfiguration config) async => true;

  @override
  Future<bool> claimInterface(UsbInterface intf) async => true;

  @override
  Future<bool> detachKernelDriver(UsbInterface intf) async => true;

  @override
  Future<bool> releaseInterface(UsbInterface intf) async => true;

  @override
  Future<Uint8List> bulkTransferIn(
    UsbEndpoint endpoint,
    int maxLength,
    int timeout,
  ) async {
    final data = await _methodChannel.invokeMethod<Uint8List>('transferIn', {
      'maxLength': maxLength,
    });
    return data ?? Uint8List(0);
  }

  @override
  Future<int> bulkTransferOut(
    UsbEndpoint endpoint,
    Uint8List data,
    int timeout,
  ) async {
    await _methodChannel.invokeMethod<void>('sendReport', {'data': data});
    return data.length;
  }

  @override
  Future<void> setAutoDetachKernelDriver(bool enable) async {}

  @override
  Stream<Uint8List> bulkTransferInStream(
    UsbEndpoint endpoint,
    int maxLength, {
    int timeout = 50,
  }) {
    final openId = _openDeviceId;
    return _inputChannel.receiveBroadcastStream().where((dynamic event) {
      if (event is! Map) return false;
      if (openId == null) return true;
      return event['deviceId']?.toString() == openId;
    }).map((dynamic event) {
      final raw = (event as Map)['data'];
      if (raw is Uint8List) return raw;
      if (raw is List<int>) return Uint8List.fromList(raw);
      return Uint8List(0);
    }).where((data) => data.isNotEmpty);
  }

  @override
  Future<void> stopBulkTransferInStream() async {}
}
