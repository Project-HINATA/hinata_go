import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinata_nfc/hinata_nfc.dart';
import 'package:hinata_nfc/src/transport/hid_bridge/hid_bridge_driverkit.dart';
import 'package:quick_usb/quick_usb.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DriverKitHID', () {
    const methodChannel = MethodChannel('test.hinata_driverkit_hid');
    const connectionChannel = EventChannel(
      'test.hinata_driverkit_hid/connection',
    );
    const inputChannel = EventChannel('test.hinata_driverkit_hid/input');

    final methodCalls = <MethodCall>[];
    var isAvailableResponse = true;
    var devicesResponse = <Map<String, dynamic>>[];

    setUp(() {
      methodCalls.clear();
      isAvailableResponse = true;
      devicesResponse = [
        {
          'id': '1a2b',
          'vendorId': 0xF822,
          'productId': 0x0147,
          'interfaceClass': 0x03,
          'productName': 'HINATA Standard',
        },
        {
          'id': '9999',
          'vendorId': 0x4348,
          'productId': 0x55E0,
          'interfaceClass': 0xFF,
          'productName': 'CH55x Bootloader',
        },
      ];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (call) async {
            methodCalls.add(call);
            switch (call.method) {
              case 'isAvailable':
                return isAvailableResponse;
              case 'getDevices':
                return devicesResponse;
              case 'open':
                final args = Map<String, dynamic>.from(call.arguments as Map);
                return {
                  'id': args['id'],
                  'vendorId': 0xF822,
                  'productId': 0x0147,
                  'interfaceClass': 0x03,
                  'productName': 'HINATA Standard Live',
                };
              case 'sendReport':
              case 'close':
                return null;
              case 'transferIn':
                return Uint8List.fromList([0xA1, 0x02, 0x00, 0x00, 0x52, 0x11]);
              case 'openDriverSettings':
                return true;
              default:
                return null;
            }
          });

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
            connectionChannel,
            MockStreamHandler.inline(onListen: (_, _) {}),
          );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
            inputChannel,
            MockStreamHandler.inline(onListen: (_, _) {}),
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(connectionChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(inputChannel, null);
    });

    test('checkHidAvailability caches platform availability', () async {
      final manager = DriverKitHID(
        methodChannel: methodChannel,
        connectionChannel: connectionChannel,
        inputChannel: inputChannel,
      );
      expect(manager.canUseHid(), isFalse);
      expect(await manager.checkHidAvailability(), isTrue);
      expect(manager.canUseHid(), isTrue);

      isAvailableResponse = false;
      expect(await manager.checkHidAvailability(), isFalse);
      expect(manager.canUseHid(), isFalse);
      await manager.dispose();
    });

    test(
      'checkHidAvailability returns false on MissingPluginException',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(methodChannel, null);

        final manager = DriverKitHID(
          methodChannel: methodChannel,
          connectionChannel: connectionChannel,
          inputChannel: inputChannel,
        );
        expect(await manager.checkHidAvailability(), isFalse);
        expect(manager.canUseHid(), isFalse);
        await manager.dispose();
      },
    );

    test('getDevices filters only HINATA vendorId 0xF822', () async {
      final manager = DriverKitHID(
        methodChannel: methodChannel,
        connectionChannel: connectionChannel,
        inputChannel: inputChannel,
      );
      final devices = await manager.getDevices();
      expect(devices, hasLength(1));
      expect(devices.single.vendorId, 0xF822);
      expect(devices.single.productId, 0x0147);
      expect(devices.single.productName, 'HINATA Standard');
      expect(devices.single.collections.length, greaterThan(2));
      await manager.dispose();
    });

    test(
      'open, sendReport, receive input report, and close work end-to-end',
      () async {
        MockStreamHandlerEventSink? inputSink;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockStreamHandler(
              inputChannel,
              MockStreamHandler.inline(
                onListen: (_, events) {
                  inputSink = events;
                },
              ),
            );

        final manager = DriverKitHID(
          methodChannel: methodChannel,
          connectionChannel: connectionChannel,
          inputChannel: inputChannel,
        );
        final devices = await manager.getDevices();
        final device = devices.single;

        final received = Completer<HIDInputReportEvent>();
        device.onInputReport((event) {
          if (!received.isCompleted) {
            received.complete(event);
          }
        });

        await device.open();
        expect(device.opened, isTrue);
        expect(device.productName, 'HINATA Standard Live');

        // Send report with a sliced ByteData view to verify offset/length handling.
        final backing = Uint8List.fromList([
          0xAA,
          0x07,
          0xFF,
          0x00,
          0x80,
          0xBB,
        ]);
        final view = ByteData.sublistView(backing, 1, 5);
        await device.sendReport(1, view);

        final sendCall = methodCalls.firstWhere(
          (c) => c.method == 'sendReport',
        );
        final sentArgs = Map<String, dynamic>.from(sendCall.arguments as Map);
        expect(
          sentArgs['data'],
          Uint8List.fromList([0x01, 0x07, 0xFF, 0x00, 0x80]),
        );

        // Ignore report belonging to another device, then accept matching device.
        inputSink!.success({
          'deviceId': 'other',
          'data': Uint8List.fromList([0x01, 0x99]),
        });
        inputSink!.success({
          'deviceId': '1a2b',
          'data': Uint8List.fromList([0x01, 0xE5, 0xDE, 0xAD, 0xBE, 0xEF]),
        });

        final report = await received.future;
        expect(report.reportId, 0x01);
        expect(
          report.data.buffer.asUint8List(
            report.data.offsetInBytes,
            report.data.lengthInBytes,
          ),
          Uint8List.fromList([0xE5, 0xDE, 0xAD, 0xBE, 0xEF]),
        );

        await device.close();
        expect(device.opened, isFalse);
        expect(methodCalls.any((c) => c.method == 'close'), isTrue);
        await manager.dispose();
      },
    );

    test(
      'hotplug connection events notify onConnect and onDisconnect',
      () async {
        MockStreamHandlerEventSink? connSink;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockStreamHandler(
              connectionChannel,
              MockStreamHandler.inline(
                onListen: (_, events) {
                  connSink = events;
                },
              ),
            );

        final manager = DriverKitHID(
          methodChannel: methodChannel,
          connectionChannel: connectionChannel,
          inputChannel: inputChannel,
        );
        await manager.checkHidAvailability();

        final attached = Completer<HIDConnectionEvent>();
        final detached = Completer<HIDConnectionEvent>();
        manager.onConnect(attached.complete);
        manager.onDisconnect(detached.complete);

        connSink!.success({
          'type': 'attached',
          'device': {
            'id': 'abcd',
            'vendorId': 0xF822,
            'productId': 0x0148,
            'productName': 'HINATA Lite',
          },
        });
        connSink!.success({
          'type': 'detached',
          'device': {
            'id': 'abcd',
            'vendorId': 0xF822,
            'productId': 0x0148,
            'productName': 'HINATA Lite',
          },
        });

        expect((await attached.future).device.productId, 0x0148);
        expect((await detached.future).device.productId, 0x0148);
        await manager.dispose();
      },
    );

    test(
      'QuickUsbDriverKit drives CH55x bootloader over DriverKit channel',
      () async {
        final quickUsb = QuickUsbDriverKit(
          methodChannel: methodChannel,
          connectionChannel: connectionChannel,
          inputChannel: inputChannel,
        );

        expect(await quickUsb.init(), isTrue);
        final list = await quickUsb.getDeviceList();
        final bootloader = list.firstWhere(
          (d) => d.vendorId == 0x4348 && d.productId == 0x55E0,
        );

        expect(await quickUsb.openDevice(bootloader), isTrue);
        final openCall = methodCalls.firstWhere((c) => c.method == 'open');
        expect(
          Map<String, dynamic>.from(openCall.arguments as Map)['startStream'],
          isFalse,
        );

        final config = await quickUsb.getConfiguration(0);
        expect(config.interfaces.single.interfaceClass, 0x03);
        final outEp = config.interfaces.single.endpoints.firstWhere(
          (e) => e.direction == UsbEndpoint.DIRECTION_OUT,
        );
        final inEp = config.interfaces.single.endpoints.firstWhere(
          (e) => e.direction == UsbEndpoint.DIRECTION_IN,
        );

        final written = await quickUsb.bulkTransferOut(
          outEp,
          Uint8List.fromList([0xA1, 0x12, 0x00]),
          1000,
        );
        expect(written, 3);

        final read = await quickUsb.bulkTransferIn(inEp, 64, 1000);
        expect(read, Uint8List.fromList([0xA1, 0x02, 0x00, 0x00, 0x52, 0x11]));

        await quickUsb.closeDevice();
      },
    );
  });
}
