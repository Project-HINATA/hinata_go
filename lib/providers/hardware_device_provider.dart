import 'dart:async';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:hinata_firmware_feature/hinata_firmware_feature.dart';
import 'package:hinata_nfc/hinata_nfc.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../models/card/card_read_result.dart';
import '../services/reader/usb_hinata_impl.dart';
import 'current_scan_session_provider.dart';
import 'firmware_provider.dart';
import 'nfc_provider.dart';

class HardwareDeviceState {
  final UsbHinataDeviceImpl? connectedDevice;
  final bool hidAvailable;
  final bool isConnecting;
  final String? error;
  final String? firmwareVersion;
  final int? productId;
  final bool isUpdating;
  final bool isNfcPollingSuspended;

  HardwareDeviceState({
    this.connectedDevice,
    this.hidAvailable = false,
    this.isConnecting = false,
    this.error,
    this.firmwareVersion,
    this.productId,
    this.isUpdating = false,
    this.isNfcPollingSuspended = false,
  });

  HardwareDeviceState copyWith({
    UsbHinataDeviceImpl? connectedDevice,
    bool? hidAvailable,
    bool? isConnecting,
    String? error,
    String? firmwareVersion,
    int? productId,
    bool? isUpdating,
    bool? isNfcPollingSuspended,
    bool clearDevice = false,
  }) {
    return HardwareDeviceState(
      connectedDevice: clearDevice
          ? null
          : (connectedDevice ?? this.connectedDevice),
      hidAvailable: hidAvailable ?? this.hidAvailable,
      isConnecting: isConnecting ?? this.isConnecting,
      error: error ?? this.error,
      firmwareVersion: clearDevice
          ? null
          : (firmwareVersion ?? this.firmwareVersion),
      productId: clearDevice ? null : (productId ?? this.productId),
      isUpdating: isUpdating ?? this.isUpdating,
      isNfcPollingSuspended:
          isNfcPollingSuspended ?? this.isNfcPollingSuspended,
    );
  }
}

class HardwareDeviceNotifier extends Notifier<HardwareDeviceState> {
  static const _hidReadyCheckInterval = Duration(milliseconds: 50);
  static const _hidReadyMaxAttempts = 60;
  static const _pollInterval = Duration(milliseconds: 16);

  int _connectGeneration = 0;
  String? _connectingDeviceKey;
  Completer<void>? _activePoll;
  bool _listenersInitialized = false;

  HIDManager get _hid => ref.read(hidManagerProvider);

  @override
  HardwareDeviceState build() {
    _listenersInitialized = false;
    final hidAvailable = _safeCanUseHid();
    if (hidAvailable) {
      _initHidListeners();
    } else {
      unawaited(_probeAsyncHidAvailability());
    }
    return HardwareDeviceState(hidAvailable: hidAvailable);
  }

  Future<void> _probeAsyncHidAvailability() async {
    try {
      final available = await _hid.checkHidAvailability();
      if (!ref.mounted || !available) {
        return;
      }
      if (!state.hidAvailable) {
        state = state.copyWith(hidAvailable: true);
      }
      _initHidListeners();
    } catch (e, s) {
      log(
        'Failed to asynchronously probe HID availability.',
        error: e,
        stackTrace: s,
      );
    }
  }

  void _initHidListeners() {
    if (_listenersInitialized) {
      return;
    }
    final canUseHid = _safeCanUseHid();
    if (!canUseHid) {
      log('HID unavailable on current platform/browser, skipping HID init.');
      return;
    }
    _listenersInitialized = true;

    _hid.onConnect((event) {
      log("Auto-connected to device: ${event.device}");
      unawaited(_connectToHidDeviceWhenReady(event.device));
    });

    _hid.onDisconnect((event) {
      log("Disconnected from device: ${event.device}");
      _connectGeneration++;

      // Protect state if we are currently flashing/updating
      if (state.isUpdating) {
        log("Ignoring disconnect during update mode.");
        return;
      }

      final usbDev = state.connectedDevice;
      if (usbDev != null &&
          usbDev.deviceId == event.device.productId.toString()) {
        unawaited(usbDev.disconnect());
        ref
            .read(currentScanSessionProvider.notifier)
            .markCardRemoved(source: 'HINATA');
        state = state.copyWith(clearDevice: true);
      }
    });

    // Try to get already connected devices
    _hid
        .getDevices()
        .then((devices) async {
          if (devices.isNotEmpty) {
            await _connectToHidDeviceWhenReady(devices.first);
          }
        })
        .catchError((Object error, StackTrace stackTrace) {
          log(
            'Failed to enumerate HID devices during init.',
            error: error,
            stackTrace: stackTrace,
          );
        });
  }

  Future<void> requestUsbDevice() async {
    state = state.copyWith(isConnecting: true, error: null);
    var available = _safeCanUseHid();
    if (!available) {
      try {
        available = await _hid.checkHidAvailability();
        if (available && ref.mounted) {
          state = state.copyWith(hidAvailable: true);
          _initHidListeners();
        }
      } catch (e, s) {
        log(
          'Failed to check HID availability on request.',
          error: e,
          stackTrace: s,
        );
      }
    }
    if (!available) {
      state = state.copyWith(
        isConnecting: false,
        error: 'USB HID is not available in this environment',
      );
      return;
    }

    try {
      final requestOptions = HIDDeviceRequestOptions(
        filters: [RequestOptionsFilter(vendorId: bridgeVendorId)],
      );
      final devices = await _hid.requestDevice(requestOptions);
      if (devices.isNotEmpty) {
        await _connectToHidDeviceWhenReady(devices.first);
      } else {
        state = state.copyWith(
          isConnecting: false,
          error: 'No device selected',
        );
      }
    } catch (e) {
      state = state.copyWith(isConnecting: false, error: e.toString());
    }
  }

  Future<bool> openDriverSettings() async {
    try {
      return await _hid.openDriverSettings();
    } catch (e, s) {
      log('Failed to open driver settings.', error: e, stackTrace: s);
      return false;
    }
  }

  Future<void> _connectToHidDeviceWhenReady(HIDDevice device) async {
    final deviceKey = _hidDeviceKey(device);
    if (_connectingDeviceKey == deviceKey) {
      return;
    }
    if (_isConnectedToHidDevice(device)) {
      return;
    }

    _connectingDeviceKey = deviceKey;
    final generation = ++_connectGeneration;
    state = state.copyWith(isConnecting: true, error: null);

    try {
      for (var attempt = 0; attempt < _hidReadyMaxAttempts; attempt++) {
        if (generation != _connectGeneration) {
          return;
        }

        if (_isHidDeviceReady(device)) {
          await _connectToHidDevice(device, generation: generation);
          return;
        }

        await Future.delayed(_hidReadyCheckInterval);
      }

      if (generation == _connectGeneration) {
        state = state.copyWith(
          isConnecting: false,
          error: 'HID device is not ready. Please reconnect the reader.',
        );
      }
    } finally {
      if (_connectingDeviceKey == deviceKey) {
        _connectingDeviceKey = null;
      }
    }
  }

  bool _isHidDeviceReady(HIDDevice device) {
    try {
      return device.collections.length > 2;
    } catch (e, s) {
      log('Failed to inspect HID device collections.', error: e, stackTrace: s);
      return false;
    }
  }

  Future<void> _connectToHidDevice(
    HIDDevice device, {
    required int generation,
  }) async {
    state = state.copyWith(isConnecting: true, error: null);
    try {
      final hinata = HinataReader(device);
      final usbImpl = UsbHinataDeviceImpl(hinata);
      await usbImpl.connect();

      if (generation != _connectGeneration) {
        await usbImpl.disconnect();
        return;
      }

      final firmVer = hinata.firmVersion;
      final pid = device.productId;

      state = state.copyWith(
        connectedDevice: usbImpl,
        isConnecting: false,
        firmwareVersion: firmVer,
        productId: pid,
      );

      if (firmwareFeatureEnabled) {
        unawaited(ref.read(firmwareProvider.notifier).requestFirmware(usbImpl));
      }

      usbImpl.connectionState.addListener(() {
        if (usbImpl.connectionState.value ==
            DeviceConnectionState.disconnected) {
          // Check if we are currently updating to prevent state clearing
          final isUpdating = ref.read(firmwareProvider).isUpdating;
          if (state.connectedDevice == usbImpl && !isUpdating) {
            state = state.copyWith(clearDevice: true);
            ref.read(firmwareProvider.notifier).reset();
          }
        }
      });
      _startPollLoop(usbImpl);
    } catch (e, s) {
      if (generation != _connectGeneration) {
        return;
      }
      log('Failed to connect HID device.', error: e, stackTrace: s);
      state = state.copyWith(isConnecting: false, error: e.toString());
    }
  }

  Future<void> _startPollLoop(UsbHinataDeviceImpl usbImpl) async {
    while (state.connectedDevice == usbImpl) {
      if (state.isNfcPollingSuspended) {
        await Future.delayed(_pollInterval);
        continue;
      }
      if (!_hid.hasFocus) {
        await Future.delayed(const Duration(milliseconds: 200));
        continue;
      }

      final activePoll = Completer<void>();
      _activePoll = activePoll;
      try {
        // 1. Phase 1: Fast poll for basic info
        final pollResult = await usbImpl.pollResult(readExtended: false);
        final scannedCard = pollResult.card;

        if (scannedCard != null) {
          debugPrint(
            '[_startPollLoop] Fast poll returned card: ${scannedCard.card.idString}, type: ${scannedCard.card.runtimeType}',
          );

          final recordResult = await ref
              .read(nfcProvider.notifier)
              .handleExternalScan(
                scannedCard,
                presenceMode: ScanPresenceMode.explicitRemoval,
              );
          debugPrint('[_startPollLoop] recordScan result: $recordResult');

          // 2. Read transit history and FeliCa blocks if not yet loaded
          final sessionState = ref.read(currentScanSessionProvider);
          debugPrint(
            '[_startPollLoop] duplicate card check: hasExtendedInfo=${scannedCard.hasExtendedInfo}, '
            'isReading=${sessionState.isReadingExtendedInfo}, '
            'isLoaded=${sessionState.isExtendedInfoLoaded}',
          );
          if (scannedCard.hasExtendedInfo &&
              !sessionState.isReadingExtendedInfo &&
              !sessionState.isExtendedInfoLoaded) {
            ref
                .read(currentScanSessionProvider.notifier)
                .setReadingExtendedInfo(true);

            // Yield to Flutter to paint Phase 1 UI immediately
            await Future.delayed(const Duration(milliseconds: 50));

            try {
              debugPrint(
                '[_startPollLoop] Starting Phase 2 sequential read...',
              );
              // Read extended card history using active card session without re-polling
              final extendedCard = await usbImpl.readExtended(
                sessionState.scannedCard ?? scannedCard,
                onProgress: ref
                    .read(currentScanSessionProvider.notifier)
                    .updateCard,
              );
              debugPrint(
                '[_startPollLoop] Phase 2 read finished. extendedCard: ${extendedCard != null ? "found" : "null"}',
              );
              if (extendedCard != null && extendedCard.hasExtendedInfo) {
                ref
                    .read(currentScanSessionProvider.notifier)
                    .updateCard(extendedCard);
                await ref
                    .read(nfcProvider.notifier)
                    .updateExternalScan(extendedCard);
              }
            } catch (e) {
              debugPrint(
                '[_startPollLoop] Error reading extended card info via USB: $e',
              );
            } finally {
              ref
                  .read(currentScanSessionProvider.notifier)
                  .finishExtendedRead();
            }
          }
        } else if (pollResult.status == CardReadStatus.noTarget) {
          final cardRemoved = ref
              .read(currentScanSessionProvider.notifier)
              .markCardMissing(source: 'HINATA');
          if (cardRemoved) {
            debugPrint(
              '[_startPollLoop] Marked HINATA card removed after transient poll misses',
            );
          }
        }
      } catch (e) {
        log("Polling error: $e");
      } finally {
        if (!activePoll.isCompleted) activePoll.complete();
        if (_activePoll == activePoll) _activePoll = null;
      }

      await Future.delayed(_pollInterval);
    }

    ref
        .read(currentScanSessionProvider.notifier)
        .markCardRemoved(source: 'HINATA');
  }

  /// How many [suspendNfcPolling] calls have not been resumed yet: polling
  /// resumes once every holder, such as an open card or a write, is done.
  int _pollingHolds = 0;

  Future<UsbHinataDeviceImpl?> suspendNfcPolling() async {
    _pollingHolds++;
    state = state.copyWith(isNfcPollingSuspended: true);
    final activePoll = _activePoll;
    if (activePoll != null) await activePoll.future;
    return state.connectedDevice;
  }

  void resumeNfcPolling() {
    if (_pollingHolds > 0) _pollingHolds--;
    if (_pollingHolds == 0 && ref.mounted) {
      state = state.copyWith(isNfcPollingSuspended: false);
    }
  }

  void setIsUpdating(bool updating) {
    state = state.copyWith(isUpdating: updating);
  }

  void disconnect() async {
    _connectGeneration++;
    _connectingDeviceKey = null;
    await state.connectedDevice?.disconnect();
    ref
        .read(currentScanSessionProvider.notifier)
        .markCardRemoved(source: 'HINATA');
    ref.read(firmwareProvider.notifier).reset();
    state = state.copyWith(clearDevice: true);
  }

  bool _safeCanUseHid() {
    try {
      return _hid.canUseHid();
    } catch (e, s) {
      log('Failed to probe HID availability.', error: e, stackTrace: s);
      return false;
    }
  }

  String _hidDeviceKey(HIDDevice device) {
    return '${device.vendorId}:${device.productId}:${device.productName}';
  }

  bool _isConnectedToHidDevice(HIDDevice device) {
    final connectedDevice = state.connectedDevice;
    return connectedDevice?.deviceId == device.productId.toString();
  }
}

final hidManagerProvider = Provider<HIDManager>((ref) => hid);

final hardwareDeviceProvider =
    NotifierProvider<HardwareDeviceNotifier, HardwareDeviceState>(() {
      return HardwareDeviceNotifier();
    });
