#include "HinataIOKitClient.h"

#include <TargetConditionals.h>
#include <stdlib.h>
#include <string.h>

#if TARGET_OS_SIMULATOR

struct HinataIOKitClient {
  int unused;
};

HinataIOKitClient *HinataIOKitClientCreate(
    void *context,
    HinataIOKitDeviceEventCallback deviceCallback,
    HinataIOKitInputReportCallback inputCallback) {
  (void)context;
  (void)deviceCallback;
  (void)inputCallback;
  return NULL;
}

void HinataIOKitClientDestroy(HinataIOKitClient *client) {
  (void)client;
}

size_t HinataIOKitClientCopyDevices(
    HinataIOKitClient *client,
    HinataIOKitDeviceEntry *outDevices,
    size_t maxDevices) {
  (void)client;
  (void)outDevices;
  (void)maxDevices;
  return 0;
}

int32_t HinataIOKitClientOpen(
    HinataIOKitClient *client,
    uint64_t registryId,
    bool startInputStream,
    HinataIOKitDeviceEntry *outDevice) {
  (void)client;
  (void)registryId;
  (void)startInputStream;
  (void)outDevice;
  return -1;
}

void HinataIOKitClientClose(HinataIOKitClient *client) {
  (void)client;
}

void HinataIOKitClientCloseDevice(HinataIOKitClient *client,
                                  uint64_t registryId) {
  (void)client;
  (void)registryId;
}

int32_t HinataIOKitClientSendReport(
    HinataIOKitClient *client,
    const uint8_t *bytes,
    uint32_t length) {
  (void)client;
  (void)bytes;
  (void)length;
  return -1;
}

int32_t HinataIOKitClientTransferIn(
    HinataIOKitClient *client,
    uint8_t *outBytes,
    uint32_t maxLength,
    uint32_t *outTransferred) {
  (void)client;
  (void)outBytes;
  (void)maxLength;
  if (outTransferred != NULL) {
    *outTransferred = 0;
  }
  return -1;
}

#else

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitKeys.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/OSMessageNotification.h>
#include <dispatch/dispatch.h>
#include <mach/mach.h>
#include <os/log.h>

#include "../HinataUsbDriver/HinataUsbProtocol.h"

#define HINATA_IOKIT_LOG(fmt, ...) \
  os_log(OS_LOG_DEFAULT, "[HinataIOKitClient] " fmt, ##__VA_ARGS__)

#define kHinataMaxTrackedDevices 16

typedef struct TrackedService {
  bool inUse;
  io_service_t service;
  HinataIOKitDeviceEntry entry;
} TrackedService;

struct HinataIOKitClient {
  dispatch_queue_t queue;
  IONotificationPortRef notifyPort;
  io_iterator_t matchedIter;
  io_iterator_t terminatedIter;

  void *context;
  HinataIOKitDeviceEventCallback deviceCallback;
  HinataIOKitInputReportCallback inputCallback;

  TrackedService devices[kHinataMaxTrackedDevices];

  io_connect_t activeConnection;
  uint64_t activeRegistryId;
  bool isOpen;
};

static uint32_t ReadCFNumberProperty(io_registry_entry_t entry,
                                     CFStringRef key,
                                     uint32_t fallback) {
  CFTypeRef ref = IORegistryEntrySearchCFProperty(
      entry, kIOServicePlane, key, kCFAllocatorDefault,
      kIORegistryIterateRecursively | kIORegistryIterateParents);
  if (ref == NULL) {
    return fallback;
  }
  uint32_t value = fallback;
  if (CFGetTypeID(ref) == CFNumberGetTypeID()) {
    int64_t tmp = 0;
    if (CFNumberGetValue((CFNumberRef)ref, kCFNumberSInt64Type, &tmp)) {
      value = (uint32_t)tmp;
    }
  }
  CFRelease(ref);
  return value;
}

static void ReadCFStringProperty(io_registry_entry_t entry,
                                 CFStringRef key,
                                 char *outBuffer,
                                 size_t outCapacity,
                                 const char *fallback) {
  if (outBuffer == NULL || outCapacity == 0) {
    return;
  }
  strlcpy(outBuffer, fallback != NULL ? fallback : "", outCapacity);

  CFTypeRef ref = IORegistryEntrySearchCFProperty(
      entry, kIOServicePlane, key, kCFAllocatorDefault,
      kIORegistryIterateRecursively | kIORegistryIterateParents);
  if (ref == NULL) {
    return;
  }
  if (CFGetTypeID(ref) == CFStringGetTypeID()) {
    CFStringGetCString((CFStringRef)ref, outBuffer, (CFIndex)outCapacity,
                       kCFStringEncodingUTF8);
  }
  CFRelease(ref);
}

static void PopulateDeviceEntry(io_service_t service,
                                uint64_t registryId,
                                HinataIOKitDeviceEntry *entry) {
  memset(entry, 0, sizeof(*entry));
  entry->registryId = registryId;
  entry->vendorId = kHinataUsbVendorId;
  entry->productId = 0;
  entry->interfaceClass = 0x03;
  strlcpy(entry->productName, "HINATA Reader", sizeof(entry->productName));

  // Query live metadata through the authorized UserClient RPC rather than
  // IORegistry property lookups, which iPadOS App Sandbox denies.
  io_connect_t connect = IO_OBJECT_NULL;
  kern_return_t kr = IOServiceOpen(service, mach_task_self(), 0, &connect);
  if (kr == kIOReturnSuccess && connect != IO_OBJECT_NULL) {
    HinataUsbDeviceInfo info = {};
    size_t infoSize = sizeof(info);
    kern_return_t infoKr = IOConnectCallStructMethod(
        connect, kHinataSelectorGetDeviceInfo, NULL, 0, &info, &infoSize);
    IOServiceClose(connect);
    if (infoKr == kIOReturnSuccess && infoSize == sizeof(info)) {
      entry->vendorId = info.vendorId;
      entry->productId = info.productId;
      entry->interfaceClass = info.interfaceClass;
      if (info.productName[0] != '\0') {
        strlcpy(entry->productName, info.productName,
                sizeof(entry->productName));
      }
      return;
    }
    HINATA_IOKIT_LOG("PopulateDeviceEntry GetDeviceInfo failed: 0x%x", infoKr);
    return;
  }

  HINATA_IOKIT_LOG("PopulateDeviceEntry IOServiceOpen failed: 0x%x", kr);
  entry->vendorId =
      ReadCFNumberProperty(service, CFSTR(kHinataPropertyVendorId),
                           kHinataUsbVendorId);
  entry->productId =
      ReadCFNumberProperty(service, CFSTR(kHinataPropertyProductId), 0);
  entry->interfaceClass =
      ReadCFNumberProperty(service, CFSTR(kHinataPropertyInterfaceClass), 0x03);
  ReadCFStringProperty(service, CFSTR(kHinataPropertyProductName),
                       entry->productName, sizeof(entry->productName),
                       "HINATA Reader");
}

static void CloseActiveConnectionLocked(HinataIOKitClient *client) {
  if (!client->isOpen || client->activeConnection == IO_OBJECT_NULL) {
    return;
  }
  IOConnectCallScalarMethod(client->activeConnection,
                            kHinataSelectorStopInputStream,
                            NULL, 0, NULL, NULL);
  IOServiceClose(client->activeConnection);
  client->activeConnection = IO_OBJECT_NULL;
  client->activeRegistryId = 0;
  client->isOpen = false;
}

static void OnInputReportAsync(void *refcon,
                               IOReturn result,
                               void **args,
                               uint32_t numArgs) {
  HinataIOKitClient *client = (HinataIOKitClient *)refcon;
  if (client == NULL || result != kIOReturnSuccess || args == NULL ||
      numArgs < 2 || !client->isOpen || client->inputCallback == NULL) {
    return;
  }

  const uint64_t rawLength = (uint64_t)(uintptr_t)args[0];
  if (rawLength == 0 || rawLength > kHinataMaxReportLength) {
    return;
  }

  const uint32_t payloadWords = numArgs - 1;
  uint8_t buffer[kHinataMaxReportLength + 8] = {0};
  const uint32_t maxWords = (kHinataMaxReportLength + 7) / 8;
  const uint32_t wordsToCopy =
      payloadWords < maxWords ? payloadWords : maxWords;

  for (uint32_t i = 0; i < wordsToCopy; ++i) {
    uint64_t word = (uint64_t)(uintptr_t)args[i + 1];
    memcpy(buffer + ((size_t)i * sizeof(uint64_t)), &word, sizeof(uint64_t));
  }

  const uint32_t availableBytes = wordsToCopy * (uint32_t)sizeof(uint64_t);
  const uint32_t byteLength =
      (uint32_t)rawLength <= availableBytes ? (uint32_t)rawLength
                                            : availableBytes;
  if (byteLength > 0) {
    client->inputCallback(client->context, client->activeRegistryId, buffer,
                          byteLength);
  }
}

static void DrainMatchedLocked(HinataIOKitClient *client,
                               io_iterator_t iterator,
                               bool notify) {
  io_service_t service = IO_OBJECT_NULL;
  while ((service = IOIteratorNext(iterator)) != IO_OBJECT_NULL) {
    uint64_t registryId = 0;
    if (IORegistryEntryGetRegistryEntryID(service, &registryId) !=
        kIOReturnSuccess) {
      HINATA_IOKIT_LOG("IORegistryEntryGetRegistryEntryID failed");
      IOObjectRelease(service);
      continue;
    }

    int existingIndex = -1;
    int freeIndex = -1;
    for (int i = 0; i < kHinataMaxTrackedDevices; ++i) {
      if (client->devices[i].inUse &&
          client->devices[i].entry.registryId == registryId) {
        existingIndex = i;
        break;
      }
      if (!client->devices[i].inUse && freeIndex < 0) {
        freeIndex = i;
      }
    }

    if (existingIndex >= 0) {
      IOObjectRelease(service);
      continue;
    }
    if (freeIndex < 0) {
      IOObjectRelease(service);
      continue;
    }

    TrackedService *slot = &client->devices[freeIndex];
    slot->inUse = true;
    slot->service = service;  // Takes ownership of iterator's retained ref.
    PopulateDeviceEntry(service, registryId, &slot->entry);
    HINATA_IOKIT_LOG(
        "Matched service registryId=0x%llx vid=0x%04x pid=0x%04x class=0x%02x notify=%d",
        registryId, slot->entry.vendorId, slot->entry.productId,
        slot->entry.interfaceClass, notify ? 1 : 0);

    if (notify && client->deviceCallback != NULL) {
      HinataIOKitDeviceEntry copy = slot->entry;
      client->deviceCallback(client->context, true, &copy);
    }
  }
}

static void DrainTerminatedLocked(HinataIOKitClient *client,
                                  io_iterator_t iterator,
                                  bool notify) {
  io_service_t service = IO_OBJECT_NULL;
  while ((service = IOIteratorNext(iterator)) != IO_OBJECT_NULL) {
    uint64_t registryId = 0;
    if (IORegistryEntryGetRegistryEntryID(service, &registryId) !=
        kIOReturnSuccess) {
      IOObjectRelease(service);
      continue;
    }
    IOObjectRelease(service);

    for (int i = 0; i < kHinataMaxTrackedDevices; ++i) {
      if (client->devices[i].inUse &&
          client->devices[i].entry.registryId == registryId) {
        HinataIOKitDeviceEntry copy = client->devices[i].entry;
        if (client->isOpen && client->activeRegistryId == registryId) {
          CloseActiveConnectionLocked(client);
        }
        if (client->devices[i].service != IO_OBJECT_NULL) {
          IOObjectRelease(client->devices[i].service);
        }
        memset(&client->devices[i], 0, sizeof(client->devices[i]));

        if (notify && client->deviceCallback != NULL) {
          client->deviceCallback(client->context, false, &copy);
        }
        break;
      }
    }
  }
}

static void OnServiceMatched(void *refcon, io_iterator_t iterator) {
  HinataIOKitClient *client = (HinataIOKitClient *)refcon;
  if (client == NULL) {
    return;
  }
  DrainMatchedLocked(client, iterator, true);
}

static void OnServiceTerminated(void *refcon, io_iterator_t iterator) {
  HinataIOKitClient *client = (HinataIOKitClient *)refcon;
  if (client == NULL) {
    return;
  }
  DrainTerminatedLocked(client, iterator, true);
}

HinataIOKitClient *HinataIOKitClientCreate(
    void *context,
    HinataIOKitDeviceEventCallback deviceCallback,
    HinataIOKitInputReportCallback inputCallback) {
  HinataIOKitClient *client =
      (HinataIOKitClient *)calloc(1, sizeof(HinataIOKitClient));
  if (client == NULL) {
    return NULL;
  }

  client->context = context;
  client->deviceCallback = deviceCallback;
  client->inputCallback = inputCallback;
  client->queue =
      dispatch_queue_create("moe.neri.hinatago.iokit", DISPATCH_QUEUE_SERIAL);
  if (client->queue == NULL) {
    free(client);
    return NULL;
  }

  client->notifyPort = IONotificationPortCreate(kIOMainPortDefault);
  if (client->notifyPort == NULL) {
    HINATA_IOKIT_LOG("IONotificationPortCreate returned NULL");
    dispatch_release(client->queue);
    free(client);
    return NULL;
  }
  IONotificationPortSetDispatchQueue(client->notifyPort, client->queue);

  CFMutableDictionaryRef matchDict = IOServiceMatching("IOUserService");
  if (matchDict == NULL) {
    HINATA_IOKIT_LOG("IOServiceMatching(IOUserService) returned NULL");
    HinataIOKitClientDestroy(client);
    return NULL;
  }

  CFStringRef userClassValue =
      CFStringCreateWithCString(kCFAllocatorDefault, kHinataUsbDriverServiceName,
                                kCFStringEncodingUTF8);
  if (userClassValue == NULL) {
    CFRelease(matchDict);
    HinataIOKitClientDestroy(client);
    return NULL;
  }
  const void *propKeys[] = {CFSTR(kIOUserClassKey)};
  const void *propVals[] = {userClassValue};
  CFDictionaryRef propMatch = CFDictionaryCreate(
      kCFAllocatorDefault, propKeys, propVals, 1,
      &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
  CFRelease(userClassValue);
  if (propMatch == NULL) {
    CFRelease(matchDict);
    HinataIOKitClientDestroy(client);
    return NULL;
  }
  CFDictionarySetValue(matchDict, CFSTR(kIOPropertyMatchKey), propMatch);
  CFRelease(propMatch);

  // IOServiceAddMatchingNotification consumes one reference per call.
  CFRetain(matchDict);

  kern_return_t kr = IOServiceAddMatchingNotification(
      client->notifyPort, kIOMatchedNotification, matchDict, OnServiceMatched,
      client, &client->matchedIter);
  if (kr != kIOReturnSuccess) {
    HINATA_IOKIT_LOG("IOServiceAddMatchingNotification(matched) failed: 0x%x",
                     kr);
    CFRelease(matchDict);
    HinataIOKitClientDestroy(client);
    return NULL;
  }

  kr = IOServiceAddMatchingNotification(
      client->notifyPort, kIOTerminatedNotification, matchDict,
      OnServiceTerminated, client, &client->terminatedIter);
  if (kr != kIOReturnSuccess) {
    HINATA_IOKIT_LOG("IOServiceAddMatchingNotification(terminated) failed: 0x%x",
                     kr);
    HinataIOKitClientDestroy(client);
    return NULL;
  }

  dispatch_sync(client->queue, ^{
    DrainMatchedLocked(client, client->matchedIter, false);
    DrainTerminatedLocked(client, client->terminatedIter, false);
  });

  size_t initialCount = 0;
  for (int i = 0; i < kHinataMaxTrackedDevices; ++i) {
    if (client->devices[i].inUse) {
      ++initialCount;
    }
  }
  HINATA_IOKIT_LOG("Client created; initial matched devices=%zu", initialCount);
  return client;
}

void HinataIOKitClientDestroy(HinataIOKitClient *client) {
  if (client == NULL) {
    return;
  }

  if (client->queue != NULL) {
    dispatch_sync(client->queue, ^{
      CloseActiveConnectionLocked(client);

      if (client->matchedIter != IO_OBJECT_NULL) {
        IOObjectRelease(client->matchedIter);
        client->matchedIter = IO_OBJECT_NULL;
      }
      if (client->terminatedIter != IO_OBJECT_NULL) {
        IOObjectRelease(client->terminatedIter);
        client->terminatedIter = IO_OBJECT_NULL;
      }
      for (int i = 0; i < kHinataMaxTrackedDevices; ++i) {
        if (client->devices[i].inUse &&
            client->devices[i].service != IO_OBJECT_NULL) {
          IOObjectRelease(client->devices[i].service);
        }
        memset(&client->devices[i], 0, sizeof(client->devices[i]));
      }
      if (client->notifyPort != NULL) {
        IONotificationPortDestroy(client->notifyPort);
        client->notifyPort = NULL;
      }
    });
    dispatch_release(client->queue);
    client->queue = NULL;
  } else if (client->notifyPort != NULL) {
    IONotificationPortDestroy(client->notifyPort);
    client->notifyPort = NULL;
  }

  free(client);
}

size_t HinataIOKitClientCopyDevices(
    HinataIOKitClient *client,
    HinataIOKitDeviceEntry *outDevices,
    size_t maxDevices) {
  if (client == NULL || outDevices == NULL || maxDevices == 0) {
    return 0;
  }

  __block size_t count = 0;
  dispatch_sync(client->queue, ^{
    for (int i = 0; i < kHinataMaxTrackedDevices && count < maxDevices; ++i) {
      if (client->devices[i].inUse) {
        outDevices[count++] = client->devices[i].entry;
      }
    }
  });
  return count;
}

int32_t HinataIOKitClientOpen(
    HinataIOKitClient *client,
    uint64_t registryId,
    bool startInputStream,
    HinataIOKitDeviceEntry *outDevice) {
  if (client == NULL) {
    return kIOReturnBadArgument;
  }

  __block kern_return_t kr = kIOReturnNotFound;
  dispatch_sync(client->queue, ^{
    TrackedService *target = NULL;
    for (int i = 0; i < kHinataMaxTrackedDevices; ++i) {
      if (client->devices[i].inUse &&
          client->devices[i].entry.registryId == registryId) {
        target = &client->devices[i];
        break;
      }
    }
    if (target == NULL || target->service == IO_OBJECT_NULL) {
      kr = kIOReturnNotFound;
      return;
    }

    if (client->isOpen && client->activeRegistryId == registryId) {
      if (outDevice != NULL) {
        *outDevice = target->entry;
      }
      kr = kIOReturnSuccess;
      return;
    }

    CloseActiveConnectionLocked(client);

    io_connect_t connect = IO_OBJECT_NULL;
    kr = IOServiceOpen(target->service, mach_task_self(), 0, &connect);
    if (kr != kIOReturnSuccess || connect == IO_OBJECT_NULL) {
      HINATA_IOKIT_LOG("IOServiceOpen(0x%llx) failed: 0x%x", registryId, kr);
      return;
    }

    // Fetch live device info from the driver.
    HinataUsbDeviceInfo info = {};
    size_t infoSize = sizeof(info);
    if (IOConnectCallStructMethod(connect, kHinataSelectorGetDeviceInfo, NULL,
                                  0, &info, &infoSize) == kIOReturnSuccess &&
        infoSize == sizeof(info)) {
      target->entry.vendorId = info.vendorId;
      target->entry.productId = info.productId;
      target->entry.interfaceClass = info.interfaceClass;
      if (info.productName[0] != '\0') {
        strlcpy(target->entry.productName, info.productName,
                sizeof(target->entry.productName));
      }
    }

    if (startInputStream) {
      // Register asynchronous Interrupt IN stream callback.
      io_async_ref64_t asyncRef = {};
      asyncRef[kIOAsyncCalloutFuncIndex] =
          (uint64_t)(uintptr_t)OnInputReportAsync;
      asyncRef[kIOAsyncCalloutRefconIndex] = (uint64_t)(uintptr_t)client;

      kr = IOConnectCallAsyncScalarMethod(
          connect, kHinataSelectorStartInputStream,
          IONotificationPortGetMachPort(client->notifyPort), asyncRef,
          kIOAsyncCalloutCount, NULL, 0, NULL, NULL);
      if (kr != kIOReturnSuccess) {
        IOServiceClose(connect);
        return;
      }
    }

    client->activeConnection = connect;
    client->activeRegistryId = registryId;
    client->isOpen = true;
    if (outDevice != NULL) {
      *outDevice = target->entry;
    }
  });

  return (int32_t)kr;
}

void HinataIOKitClientClose(HinataIOKitClient *client) {
  HinataIOKitClientCloseDevice(client, 0);
}

void HinataIOKitClientCloseDevice(HinataIOKitClient *client,
                                  uint64_t registryId) {
  if (client == NULL) {
    return;
  }
  dispatch_sync(client->queue, ^{
    if (registryId != 0 && client->activeRegistryId != registryId) {
      return;
    }
    CloseActiveConnectionLocked(client);
  });
}

int32_t HinataIOKitClientSendReport(
    HinataIOKitClient *client,
    const uint8_t *bytes,
    uint32_t length) {
  if (client == NULL || bytes == NULL || length == 0 ||
      length > kHinataMaxReportLength) {
    return kIOReturnBadArgument;
  }

  __block kern_return_t kr = kIOReturnNotOpen;
  dispatch_sync(client->queue, ^{
    if (!client->isOpen || client->activeConnection == IO_OBJECT_NULL) {
      kr = kIOReturnNotOpen;
      return;
    }
    kr = IOConnectCallStructMethod(client->activeConnection,
                                   kHinataSelectorSendReport, bytes, length,
                                   NULL, NULL);
  });
  return (int32_t)kr;
}

int32_t HinataIOKitClientTransferIn(
    HinataIOKitClient *client,
    uint8_t *outBytes,
    uint32_t maxLength,
    uint32_t *outTransferred) {
  if (client == NULL || outBytes == NULL || outTransferred == NULL ||
      maxLength == 0) {
    return kIOReturnBadArgument;
  }

  *outTransferred = 0;
  const size_t clampedMax = maxLength > kHinataMaxReportLength
                                ? kHinataMaxReportLength
                                : (size_t)maxLength;
  __block kern_return_t kr = kIOReturnNotOpen;
  __block size_t outSize = clampedMax;
  dispatch_sync(client->queue, ^{
    if (!client->isOpen || client->activeConnection == IO_OBJECT_NULL) {
      kr = kIOReturnNotOpen;
      return;
    }
    kr = IOConnectCallStructMethod(client->activeConnection,
                                   kHinataSelectorTransferIn, NULL, 0,
                                   outBytes, &outSize);
  });
  if (kr == kIOReturnSuccess) {
    *outTransferred = (uint32_t)outSize;
  }
  return (int32_t)kr;
}

#endif /* TARGET_OS_SIMULATOR */
