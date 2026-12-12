#ifndef HINATA_IOKIT_CLIENT_H
#define HINATA_IOKIT_CLIENT_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct HinataIOKitClient HinataIOKitClient;

typedef struct HinataIOKitDeviceEntry {
  uint64_t registryId;
  uint32_t vendorId;
  uint32_t productId;
  uint32_t interfaceClass;
  char productName[128];
} HinataIOKitDeviceEntry;

typedef void (*HinataIOKitDeviceEventCallback)(
    void *context,
    bool attached,
    const HinataIOKitDeviceEntry *device);

typedef void (*HinataIOKitInputReportCallback)(
    void *context,
    uint64_t registryId,
    const uint8_t *bytes,
    uint32_t length);

HinataIOKitClient *HinataIOKitClientCreate(
    void *context,
    HinataIOKitDeviceEventCallback deviceCallback,
    HinataIOKitInputReportCallback inputCallback);

void HinataIOKitClientDestroy(HinataIOKitClient *client);

size_t HinataIOKitClientCopyDevices(
    HinataIOKitClient *client,
    HinataIOKitDeviceEntry *outDevices,
    size_t maxDevices);

int32_t HinataIOKitClientOpen(
    HinataIOKitClient *client,
    uint64_t registryId,
    bool startInputStream,
    HinataIOKitDeviceEntry *outDevice);

void HinataIOKitClientClose(HinataIOKitClient *client);

void HinataIOKitClientCloseDevice(
    HinataIOKitClient *client,
    uint64_t registryId);

int32_t HinataIOKitClientSendReport(
    HinataIOKitClient *client,
    const uint8_t *bytes,
    uint32_t length);

int32_t HinataIOKitClientTransferIn(
    HinataIOKitClient *client,
    uint8_t *outBytes,
    uint32_t maxLength,
    uint32_t *outTransferred);

#ifdef __cplusplus
}
#endif

#endif /* HINATA_IOKIT_CLIENT_H */
