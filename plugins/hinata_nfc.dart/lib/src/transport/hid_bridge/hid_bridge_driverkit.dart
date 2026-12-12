import 'dart:async';
import 'dart:developer';

import 'package:flutter/services.dart';

import 'hid_bridge_interface.dart';

const driverKitHidMethodChannelName = 'hinata_driverkit_hid';
const driverKitHidConnectionChannelName = 'hinata_driverkit_hid/connection';
const driverKitHidInputChannelName = 'hinata_driverkit_hid/input';

const _driverKitBridgeVendorId = 0xF822;

class DriverKitHIDDevice extends HIDDevice {
  DriverKitHIDDevice({
    required this.id,
    required this.vendorId,
    required int productId,
    required String productName,
    required MethodChannel methodChannel,
    required EventChannel inputChannel,
  }) : _productId = productId,
       _productName = productName,
       _methodChannel = methodChannel,
       _inputChannel = inputChannel;

  factory DriverKitHIDDevice.fromMap(
    Map<dynamic, dynamic> map, {
    required MethodChannel methodChannel,
    required EventChannel inputChannel,
  }) {
    return DriverKitHIDDevice(
      id: map['id']?.toString() ?? '',
      vendorId: (map['vendorId'] as num?)?.toInt() ?? 0,
      productId: (map['productId'] as num?)?.toInt() ?? 0,
      productName: map['productName']?.toString() ?? '',
      methodChannel: methodChannel,
      inputChannel: inputChannel,
    );
  }

  final String id;
  @override
  final int vendorId;
  int _productId;
  String _productName;
  final MethodChannel _methodChannel;
  final EventChannel _inputChannel;

  bool _opened = false;
  Function(HIDInputReportEvent)? _inputReportHandler;
  StreamSubscription<dynamic>? _inputSubscription;

  @override
  int get productId => _productId;

  @override
  String get productName => _productName;

  @override
  bool get opened => _opened;

  @override
  List<HIDCollectionInfo> get collections =>
      List.filled(3, HIDCollectionInfo());

  @override
  Future<void> open() async {
    if (_opened) return;
    final info = await _methodChannel.invokeMapMethod<String, dynamic>('open', {
      'id': id,
      'startStream': true,
    });
    if (info != null) {
      final pid = (info['productId'] as num?)?.toInt();
      if (pid != null && pid != 0) {
        _productId = pid;
      }
      final name = info['productName']?.toString();
      if (name != null && name.isNotEmpty) {
        _productName = name;
      }
    }
    _opened = true;
    _startInputListener();
  }

  @override
  Future<void> close() async {
    _opened = false;
    await _inputSubscription?.cancel();
    _inputSubscription = null;
    try {
      await _methodChannel.invokeMethod<void>('close', {'id': id});
    } catch (e, s) {
      log('Error closing DriverKit HID device.', error: e, stackTrace: s);
    }
  }

  @override
  Future<void> sendReport(int reportId, ByteData data) async {
    if (!_opened) return;
    final payload = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final buffer = Uint8List(payload.length + 1);
    buffer[0] = reportId & 0xFF;
    buffer.setRange(1, buffer.length, payload);
    await _methodChannel.invokeMethod<void>('sendReport', {'data': buffer});
  }

  @override
  void onInputReport(Function(HIDInputReportEvent)? callback) {
    _inputReportHandler = callback;
  }

  void _startInputListener() {
    _inputSubscription?.cancel();
    _inputSubscription = _inputChannel.receiveBroadcastStream().listen(
      (dynamic event) {
        if (!_opened || _inputReportHandler == null || event is! Map) {
          return;
        }
        final eventDeviceId = event['deviceId']?.toString();
        if (eventDeviceId != null && eventDeviceId != id) {
          return;
        }
        final raw = event['data'];
        final Uint8List data;
        if (raw is Uint8List) {
          data = raw;
        } else if (raw is List<int>) {
          data = Uint8List.fromList(raw);
        } else {
          return;
        }
        if (data.isEmpty) return;

        final reportId = data[0];
        final payload = data.sublist(1);
        _inputReportHandler!(
          HIDInputReportEvent(reportId, ByteData.sublistView(payload)),
        );
      },
      onError: (Object error, StackTrace stackTrace) {
        log(
          'DriverKit HID input stream error.',
          error: error,
          stackTrace: stackTrace,
        );
      },
    );
  }

  @override
  String toString() =>
      'DriverKitHIDDevice(id: $id, PID: ${productId.toRadixString(16)})';
}

class DriverKitHID extends HIDManager {
  DriverKitHID({
    MethodChannel? methodChannel,
    EventChannel? connectionChannel,
    EventChannel? inputChannel,
  }) : _methodChannel =
           methodChannel ?? const MethodChannel(driverKitHidMethodChannelName),
       _connectionChannel =
           connectionChannel ??
           const EventChannel(driverKitHidConnectionChannelName),
       _inputChannel =
           inputChannel ?? const EventChannel(driverKitHidInputChannelName);

  final MethodChannel _methodChannel;
  final EventChannel _connectionChannel;
  final EventChannel _inputChannel;

  final List<Function(HIDConnectionEvent)> _connectCallbacks = [];
  final List<Function(HIDConnectionEvent)> _disconnectCallbacks = [];
  StreamSubscription<dynamic>? _connectionSubscription;

  bool _available = false;
  bool _availabilityChecked = false;

  @override
  bool canUseHid() => _available;

  @override
  Future<bool> checkHidAvailability() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('isAvailable');
      _available = result ?? false;
      _availabilityChecked = true;
      return _available;
    } on MissingPluginException {
      _available = false;
      _availabilityChecked = true;
      return false;
    } on PlatformException catch (e, s) {
      log(
        'Failed to probe DriverKit HID availability.',
        error: e,
        stackTrace: s,
      );
      _available = false;
      _availabilityChecked = true;
      return false;
    }
  }

  @override
  Future<bool> openDriverSettings() async {
    try {
      return await _methodChannel.invokeMethod<bool>('openDriverSettings') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  void onConnect(Function(HIDConnectionEvent) callback) {
    _ensureConnectionListener();
    _connectCallbacks.add(callback);
  }

  @override
  void onDisconnect(Function(HIDConnectionEvent) callback) {
    _ensureConnectionListener();
    _disconnectCallbacks.add(callback);
  }

  @override
  Future<List<HIDDevice>> getDevices() async {
    if (!_availabilityChecked) {
      await checkHidAvailability();
    }
    if (!_available) {
      return const [];
    }

    _ensureConnectionListener();
    final rawList = await _methodChannel.invokeListMethod<dynamic>(
      'getDevices',
    );
    if (rawList == null) {
      return const [];
    }

    return rawList
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (entry) => DriverKitHIDDevice.fromMap(
            entry,
            methodChannel: _methodChannel,
            inputChannel: _inputChannel,
          ),
        )
        .where((device) => device.vendorId == _driverKitBridgeVendorId)
        .toList();
  }

  @override
  Future<List<HIDDevice>> requestDevice(HIDDeviceRequestOptions options) async {
    final devices = await getDevices();
    if (options.filters.isEmpty) {
      return devices;
    }
    final allowedVendorIds = options.filters.map((f) => f.vendorId).toSet();
    return devices
        .where((device) => allowedVendorIds.contains(device.vendorId))
        .toList();
  }

  @override
  bool get hasFocus => true;

  void _ensureConnectionListener() {
    if (!_available || _connectionSubscription != null) {
      return;
    }

    _connectionSubscription = _connectionChannel
        .receiveBroadcastStream()
        .listen(
          (dynamic event) {
            if (event is! Map) return;
            final type = event['type']?.toString();
            final rawDevice = event['device'];
            if (rawDevice is! Map) return;

            final device = DriverKitHIDDevice.fromMap(
              rawDevice,
              methodChannel: _methodChannel,
              inputChannel: _inputChannel,
            );
            if (device.vendorId != _driverKitBridgeVendorId) {
              return;
            }

            final hidEvent = HIDConnectionEvent(device);
            final callbacks = switch (type) {
              'attached' => _connectCallbacks,
              'detached' => _disconnectCallbacks,
              _ => null,
            };
            if (callbacks == null) return;

            for (final callback in List<Function(HIDConnectionEvent)>.from(
              callbacks,
            )) {
              callback(hidEvent);
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            log(
              'DriverKit hotplug listener error.',
              error: error,
              stackTrace: stackTrace,
            );
          },
        );
  }

  Future<void> dispose() async {
    await _connectionSubscription?.cancel();
    _connectionSubscription = null;
    _connectCallbacks.clear();
    _disconnectCallbacks.clear();
  }
}
