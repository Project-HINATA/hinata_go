#ifndef HINATA_USB_PROTOCOL_H
#define HINATA_USB_PROTOCOL_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Service class published by the DriverKit extension.
#define kHinataUsbDriverServiceName "HinataUsbDriver"

// HINATA USB Vendor ID (0xF822 = 63522).
#define kHinataUsbVendorId 0xF822

// WCH CH55x ISP Bootloader IDs used by firmware updates (0x4348:0x55E0).
#define kHinataBootloaderVendorId 0x4348
#define kHinataBootloaderProductId 0x55E0

// IORegistry property keys published by HinataUsbDriver for pre-open enumeration.
#define kHinataPropertyVendorId "HinataVendorID"
#define kHinataPropertyProductId "HinataProductID"
#define kHinataPropertyInterfaceClass "HinataInterfaceClass"
#define kHinataPropertyProductName "HinataProductName"

// Maximum packet length supported over IOUserClient.
// AsyncCompletion carries up to 16 uint64_t scalars: scalar[0] = byte length,
// scalar[1..15] = up to 120 raw bytes (covers 64-byte HID & bootloader packets).
#define kHinataMaxReportLength 120
#define kHinataAsyncScalarCount 16
#define kHinataProductNameMaxBytes 128

enum HinataUsbExternalMethodSelector {
  kHinataSelectorGetDeviceInfo = 0,
  kHinataSelectorSendReport = 1,
  kHinataSelectorStartInputStream = 2,
  kHinataSelectorStopInputStream = 3,
  kHinataSelectorTransferIn = 4,
  kHinataSelectorCount
};

typedef struct HinataUsbDeviceInfo {
  uint32_t vendorId;
  uint32_t productId;
  uint32_t interfaceClass;
  uint32_t maxInPacketSize;
  uint32_t maxOutPacketSize;
  char productName[kHinataProductNameMaxBytes];
} HinataUsbDeviceInfo;

#ifdef __cplusplus
}
#endif

#endif /* HINATA_USB_PROTOCOL_H */
