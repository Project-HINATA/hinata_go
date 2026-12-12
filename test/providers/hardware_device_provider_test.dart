import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hinata_go/providers/card_emulator_provider.dart';
import 'package:hinata_go/providers/card_writer_provider.dart';
import 'package:hinata_go/providers/hardware_device_provider.dart';
import 'package:hinata_go/services/reader/usb_hinata_impl.dart';
import 'package:hinata_nfc/hinata_nfc.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

class _FakeAsyncHidManager extends HIDManager {
  _FakeAsyncHidManager({required this.asyncAvailable});

  final bool asyncAvailable;

  bool _available = false;
  int checkCount = 0;
  int onConnectRegistrations = 0;
  int getDevicesCalls = 0;
  int openSettingsCalls = 0;

  @override
  bool canUseHid() => _available;

  @override
  Future<bool> checkHidAvailability() async {
    checkCount++;
    await Future<void>.delayed(Duration.zero);
    _available = asyncAvailable;
    return _available;
  }

  @override
  Future<bool> openDriverSettings() async {
    openSettingsCalls++;
    return true;
  }

  @override
  Future<List<HIDDevice>> getDevices() async {
    getDevicesCalls++;
    return const [];
  }

  @override
  bool get hasFocus => true;

  @override
  void onConnect(Function(HIDConnectionEvent) callback) {
    onConnectRegistrations++;
  }

  @override
  void onDisconnect(Function(HIDConnectionEvent) callback) {}

  @override
  Future<List<HIDDevice>> requestDevice(HIDDeviceRequestOptions options) async {
    return const [];
  }
}

class _DummyHidDevice extends HIDDevice {
  @override
  List<HIDCollectionInfo> get collections =>
      List.filled(3, HIDCollectionInfo());

  @override
  Future<void> close() async {}

  @override
  void onInputReport(Function(HIDInputReportEvent)? callback) {}

  @override
  Future<void> open() async {}

  @override
  bool get opened => true;

  @override
  int get productId => 0x0147;

  @override
  String get productName => 'HINATA Standard';

  @override
  Future<void> sendReport(int reportId, ByteData data) async {}

  @override
  int get vendorId => 0xF822;
}

class _ConnectedHardwareNotifier extends HardwareDeviceNotifier {
  _ConnectedHardwareNotifier(this._device);

  final UsbHinataDeviceImpl? _device;

  @override
  HardwareDeviceState build() {
    return HardwareDeviceState(
      hidAvailable: true,
      connectedDevice: _device,
      productId: _device?.productId,
    );
  }
}

void main() {
  group('HardwareDeviceNotifier async DriverKit availability', () {
    test(
      'enables HID and initializes listeners when async check succeeds',
      () async {
        final fakeHid = _FakeAsyncHidManager(asyncAvailable: true);
        final container = ProviderContainer(
          overrides: [hidManagerProvider.overrideWithValue(fakeHid)],
        );
        addTearDown(container.dispose);

        expect(container.read(hardwareDeviceProvider).hidAvailable, isFalse);

        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(container.read(hardwareDeviceProvider).hidAvailable, isTrue);
        expect(fakeHid.checkCount, 1);
        expect(fakeHid.onConnectRegistrations, 1);
        expect(fakeHid.getDevicesCalls, 1);

        final opened = await container
            .read(hardwareDeviceProvider.notifier)
            .openDriverSettings();
        expect(opened, isTrue);
        expect(fakeHid.openSettingsCalls, 1);
      },
    );

    test('keeps HID disabled when async check returns false', () async {
      final fakeHid = _FakeAsyncHidManager(asyncAvailable: false);
      final container = ProviderContainer(
        overrides: [hidManagerProvider.overrideWithValue(fakeHid)],
      );
      addTearDown(container.dispose);

      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(container.read(hardwareDeviceProvider).hidAvailable, isFalse);
      expect(fakeHid.checkCount, 1);
      expect(fakeHid.onConnectRegistrations, 0);
      expect(fakeHid.getDevicesCalls, 0);
    });
  });

  group('Reader-backed card emulation and writing availability', () {
    test(
      'enables card emulator and writer when HINATA reader is connected',
      () {
        final device = UsbHinataDeviceImpl(HinataReader(_DummyHidDevice()));
        final container = ProviderContainer(
          overrides: [
            hardwareDeviceProvider.overrideWith(
              () => _ConnectedHardwareNotifier(device),
            ),
          ],
        );
        addTearDown(() {
          device.dispose();
          container.dispose();
        });

        expect(container.read(cardEmulatorAvailableProvider), isTrue);
        expect(container.read(cardWriterAvailableProvider), isTrue);
      },
    );

    test('disables card emulator when no reader is connected', () {
      final container = ProviderContainer(
        overrides: [
          hardwareDeviceProvider.overrideWith(
            () => _ConnectedHardwareNotifier(null),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(cardEmulatorAvailableProvider), isFalse);
    });
  });
}
