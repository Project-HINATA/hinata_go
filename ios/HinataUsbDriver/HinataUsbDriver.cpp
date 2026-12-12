#include <os/log.h>
#include <string.h>

#include <DriverKit/IOBufferMemoryDescriptor.h>
#include <DriverKit/IODispatchQueue.h>
#include <DriverKit/IOLib.h>
#include <DriverKit/IOMemoryDescriptor.h>
#include <DriverKit/OSCollections.h>
#include <DriverKit/OSDictionary.h>
#include <DriverKit/OSNumber.h>
#include <DriverKit/OSString.h>
#include <USBDriverKit/AppleUSBDefinitions.h>
#include <USBDriverKit/AppleUSBDescriptorParsing.h>
#include <USBDriverKit/IOUSBHostDevice.h>
#include <USBDriverKit/USBDriverKitDefs.h>

#include "HinataUsbDriver.h"
#include "HinataUsbProtocol.h"
#include "HinataUsbUserClient.h"

#define HINATA_LOG(fmt, ...) \
  os_log(OS_LOG_DEFAULT, "HinataUsbDriver: " fmt "\n", ##__VA_ARGS__)

static constexpr uint32_t kDefaultMaxPacketSize = 64;
static constexpr uint32_t kSendTimeoutMs = 1000;

struct HinataUsbDriver_IVars {
  IOUSBHostInterface *interface;
  IOUSBHostPipe *inPipe;
  IOUSBHostPipe *outPipe;
  IOBufferMemoryDescriptor *rxBuffer;
  IOBufferMemoryDescriptor *txBuffer;
  OSAction *readAction;
  IODispatchQueue *driverQueue;

  HinataUsbUserClient *streamingClient;
  bool isRunning;
  bool isStreaming;
  bool readInFlight;
  bool inIsInterrupt;
  bool outIsInterrupt;

  HinataUsbDeviceInfo deviceInfo;
};

static void DecodeUsbStringDescriptorUtf8(const IOUSBStringDescriptor *desc,
                                          char *outBuffer,
                                          size_t outCapacity) {
  if (outBuffer == nullptr || outCapacity == 0) {
    return;
  }
  outBuffer[0] = '\0';
  if (desc == nullptr || desc->bLength < 2) {
    return;
  }

  const size_t utf16Bytes = static_cast<size_t>(desc->bLength - 2);
  const size_t utf16Count = utf16Bytes / 2;
  const uint8_t *raw = reinterpret_cast<const uint8_t *>(desc->bString);

  size_t outPos = 0;
  for (size_t i = 0; i < utf16Count && outPos + 1 < outCapacity; ++i) {
    const uint16_t codeUnit =
        static_cast<uint16_t>(raw[i * 2]) |
        (static_cast<uint16_t>(raw[i * 2 + 1]) << 8);
    if (codeUnit == 0) {
      break;
    }
    if (codeUnit < 0x80) {
      outBuffer[outPos++] = static_cast<char>(codeUnit);
    } else if (codeUnit < 0x800) {
      if (outPos + 2 >= outCapacity) {
        break;
      }
      outBuffer[outPos++] = static_cast<char>(0xC0 | (codeUnit >> 6));
      outBuffer[outPos++] = static_cast<char>(0x80 | (codeUnit & 0x3F));
    } else {
      if (outPos + 3 >= outCapacity) {
        break;
      }
      outBuffer[outPos++] = static_cast<char>(0xE0 | (codeUnit >> 12));
      outBuffer[outPos++] =
          static_cast<char>(0x80 | ((codeUnit >> 6) & 0x3F));
      outBuffer[outPos++] = static_cast<char>(0x80 | (codeUnit & 0x3F));
    }
  }
  outBuffer[outPos] = '\0';
}

static kern_return_t ScheduleNextReadLocked(HinataUsbDriver_IVars *ivars) {
  if (ivars == nullptr || !ivars->isRunning || !ivars->isStreaming ||
      ivars->readInFlight || ivars->inPipe == nullptr ||
      ivars->rxBuffer == nullptr || ivars->readAction == nullptr) {
    return kIOReturnSuccess;
  }

  const uint32_t readLen =
      ivars->deviceInfo.maxInPacketSize > 0
          ? ivars->deviceInfo.maxInPacketSize
          : kDefaultMaxPacketSize;
  ivars->readInFlight = true;
  const kern_return_t ret =
      ivars->inPipe->AsyncIO(ivars->rxBuffer, readLen, ivars->readAction, 0);
  if (ret != kIOReturnSuccess) {
    ivars->readInFlight = false;
    HINATA_LOG("AsyncIO failed: 0x%x", ret);
  }
  return ret;
}

bool HinataUsbDriver::init() {
  if (!super::init()) {
    return false;
  }

  ivars = IONewZero(HinataUsbDriver_IVars, 1);
  if (ivars == nullptr) {
    return false;
  }

  return true;
}

void HinataUsbDriver::free() {
  if (ivars != nullptr) {
    OSSafeReleaseNULL(ivars->readAction);
    OSSafeReleaseNULL(ivars->rxBuffer);
    OSSafeReleaseNULL(ivars->txBuffer);
    OSSafeReleaseNULL(ivars->inPipe);
    OSSafeReleaseNULL(ivars->outPipe);
    OSSafeReleaseNULL(ivars->interface);
    OSSafeReleaseNULL(ivars->driverQueue);
    OSSafeReleaseNULL(ivars->streamingClient);
    IOSafeDeleteNULL(ivars, HinataUsbDriver_IVars, 1);
  }
  super::free();
}

kern_return_t IMPL(HinataUsbDriver, Start) {
  kern_return_t ret = Start(provider, SUPERDISPATCH);
  if (ret != kIOReturnSuccess) {
    HINATA_LOG("super::Start failed: 0x%x", ret);
    return ret;
  }

  ret = CopyDispatchQueue(kIOServiceDefaultQueueName, &ivars->driverQueue);
  if (ret != kIOReturnSuccess || ivars->driverQueue == nullptr) {
    HINATA_LOG("CopyDispatchQueue failed: 0x%x", ret);
    return ret != kIOReturnSuccess ? ret : kIOReturnNoResources;
  }

  ivars->interface = OSDynamicCast(IOUSBHostInterface, provider);
  if (ivars->interface == nullptr) {
    HINATA_LOG("Provider is not IOUSBHostInterface");
    return kIOReturnBadArgument;
  }
  ivars->interface->retain();

  ret = ivars->interface->Open(this, 0, 0);
  if (ret != kIOReturnSuccess) {
    HINATA_LOG("Failed to open IOUSBHostInterface: 0x%x", ret);
    return ret;
  }

  // Read device metadata (VID, PID, Product Name) from the parent device.
  ivars->deviceInfo.vendorId = kHinataUsbVendorId;
  ivars->deviceInfo.productId = 0;
  ivars->deviceInfo.interfaceClass = 0x03;
  ivars->deviceInfo.maxInPacketSize = kDefaultMaxPacketSize;
  ivars->deviceInfo.maxOutPacketSize = kDefaultMaxPacketSize;
  strlcpy(ivars->deviceInfo.productName, "HINATA Reader",
          sizeof(ivars->deviceInfo.productName));

  IOUSBHostDevice *usbDevice = nullptr;
  if (ivars->interface->CopyDevice(&usbDevice) == kIOReturnSuccess &&
      usbDevice != nullptr) {
    const IOUSBDeviceDescriptor *deviceDesc = usbDevice->CopyDeviceDescriptor();
    if (deviceDesc != nullptr) {
      ivars->deviceInfo.vendorId = deviceDesc->idVendor;
      ivars->deviceInfo.productId = deviceDesc->idProduct;
      if (deviceDesc->iProduct != 0) {
        const IOUSBStringDescriptor *productDesc =
            usbDevice->CopyStringDescriptor(deviceDesc->iProduct);
        if (productDesc != nullptr) {
          char decoded[kHinataProductNameMaxBytes] = {0};
          DecodeUsbStringDescriptorUtf8(productDesc, decoded, sizeof(decoded));
          if (decoded[0] != '\0') {
            strlcpy(ivars->deviceInfo.productName, decoded,
                    sizeof(ivars->deviceInfo.productName));
          }
          IOUSBHostFreeDescriptor(productDesc);
        }
      }
      IOUSBHostFreeDescriptor(deviceDesc);
    }
    usbDevice->release();
  }

  // Locate Interrupt/Bulk IN and OUT endpoints on this HID interface.
  const IOUSBConfigurationDescriptor *configDesc =
      ivars->interface->CopyConfigurationDescriptor();
  if (configDesc == nullptr) {
    HINATA_LOG("CopyConfigurationDescriptor returned null");
    ivars->interface->Close(this, 0);
    return kIOReturnError;
  }

  const IOUSBInterfaceDescriptor *interfaceDesc =
      ivars->interface->GetInterfaceDescriptor(configDesc);
  if (interfaceDesc == nullptr) {
    HINATA_LOG("GetInterfaceDescriptor returned null");
    IOUSBHostFreeDescriptor(configDesc);
    ivars->interface->Close(this, 0);
    return kIOReturnError;
  }
  ivars->deviceInfo.interfaceClass = interfaceDesc->bInterfaceClass;
  HINATA_LOG("Start vid=0x%04x pid=0x%04x ifNum=%u class=0x%02x",
             ivars->deviceInfo.vendorId, ivars->deviceInfo.productId,
             interfaceDesc->bInterfaceNumber, interfaceDesc->bInterfaceClass);

  if (ivars->deviceInfo.vendorId == kHinataUsbVendorId &&
      interfaceDesc->bInterfaceClass != 0x03) {
    HINATA_LOG("Skipping non-HID interface %u (class=0x%02x)",
               interfaceDesc->bInterfaceNumber, interfaceDesc->bInterfaceClass);
    IOUSBHostFreeDescriptor(configDesc);
    ivars->interface->Close(this, 0);
    return kIOReturnUnsupported;
  }
  if (ivars->deviceInfo.vendorId == kHinataBootloaderVendorId &&
      interfaceDesc->bInterfaceClass != 0xFF) {
    HINATA_LOG("Skipping non-vendor bootloader interface %u (class=0x%02x)",
               interfaceDesc->bInterfaceNumber, interfaceDesc->bInterfaceClass);
    IOUSBHostFreeDescriptor(configDesc);
    ivars->interface->Close(this, 0);
    return kIOReturnUnsupported;
  }

  uint8_t inAddress = 0;
  uint8_t outAddress = 0;
  const IOUSBEndpointDescriptor *epDesc = nullptr;
  while ((epDesc = IOUSBGetNextEndpointDescriptor(
              configDesc, interfaceDesc,
              reinterpret_cast<const IOUSBDescriptorHeader *>(epDesc))) !=
         nullptr) {
    const uint8_t epType = IOUSBGetEndpointType(epDesc);
    if (epType != kIOUSBEndpointTypeInterrupt &&
        epType != kIOUSBEndpointTypeBulk) {
      continue;
    }

    const uint8_t direction = IOUSBGetEndpointDirection(epDesc);
    const uint8_t address = IOUSBGetEndpointAddress(epDesc);
    uint16_t maxPacketSize = epDesc->wMaxPacketSize & 0x07FF;
    if (maxPacketSize == 0 || maxPacketSize > kHinataMaxReportLength) {
      maxPacketSize = kDefaultMaxPacketSize;
    }

    if (direction == kIOUSBEndpointDirectionIn && inAddress == 0) {
      inAddress = address;
      ivars->inIsInterrupt = (epType == kIOUSBEndpointTypeInterrupt);
      ivars->deviceInfo.maxInPacketSize = maxPacketSize;
    } else if (direction == kIOUSBEndpointDirectionOut && outAddress == 0) {
      outAddress = address;
      ivars->outIsInterrupt = (epType == kIOUSBEndpointTypeInterrupt);
      ivars->deviceInfo.maxOutPacketSize = maxPacketSize;
    }
  }
  IOUSBHostFreeDescriptor(configDesc);

  if (inAddress == 0 || outAddress == 0) {
    HINATA_LOG("Missing IN (0x%02x) or OUT (0x%02x) endpoint", inAddress,
               outAddress);
    ivars->interface->Close(this, 0);
    return kIOReturnNotFound;
  }

  ret = ivars->interface->CopyPipe(inAddress, &ivars->inPipe);
  if (ret != kIOReturnSuccess || ivars->inPipe == nullptr) {
    HINATA_LOG("CopyPipe(IN 0x%02x) failed: 0x%x", inAddress, ret);
    ivars->interface->Close(this, 0);
    return ret != kIOReturnSuccess ? ret : kIOReturnError;
  }

  ret = ivars->interface->CopyPipe(outAddress, &ivars->outPipe);
  if (ret != kIOReturnSuccess || ivars->outPipe == nullptr) {
    HINATA_LOG("CopyPipe(OUT 0x%02x) failed: 0x%x", outAddress, ret);
    ivars->interface->Close(this, 0);
    return ret != kIOReturnSuccess ? ret : kIOReturnError;
  }

  ret = ivars->interface->CreateIOBuffer(kIOMemoryDirectionIn,
                                         kHinataMaxReportLength,
                                         &ivars->rxBuffer);
  if (ret != kIOReturnSuccess || ivars->rxBuffer == nullptr) {
    HINATA_LOG("CreateIOBuffer(RX) failed: 0x%x", ret);
    ivars->interface->Close(this, 0);
    return ret != kIOReturnSuccess ? ret : kIOReturnNoMemory;
  }

  // Allocate TX descriptor directly in the dext address space with InOut
  // permissions so CPU writes (memcpy) and USB OUT DMA both have write/read access.
  ret = IOBufferMemoryDescriptor::Create(
      kIOMemoryDirectionInOut, kHinataMaxReportLength, 0, &ivars->txBuffer);
  if (ret == kIOReturnSuccess && ivars->txBuffer != nullptr) {
    ret = ivars->txBuffer->SetLength(kHinataMaxReportLength);
  }
  if (ret != kIOReturnSuccess || ivars->txBuffer == nullptr) {
    HINATA_LOG("Allocate TX buffer failed: 0x%x", ret);
    ivars->interface->Close(this, 0);
    return ret != kIOReturnSuccess ? ret : kIOReturnNoMemory;
  }

  ret = CreateActionCompleteRead(0, &ivars->readAction);
  if (ret != kIOReturnSuccess || ivars->readAction == nullptr) {
    HINATA_LOG("CreateActionCompleteRead failed: 0x%x", ret);
    ivars->interface->Close(this, 0);
    return ret != kIOReturnSuccess ? ret : kIOReturnNoResources;
  }

  // Publish device metadata to IORegistry so the host app can list devices
  // before opening an IOUserClient connection.
  OSDictionary *props = OSDictionary::withCapacity(4);
  if (props != nullptr) {
    OSNumber *vidNum = OSNumber::withNumber(ivars->deviceInfo.vendorId, 32);
    OSNumber *pidNum = OSNumber::withNumber(ivars->deviceInfo.productId, 32);
    OSNumber *classNum =
        OSNumber::withNumber(ivars->deviceInfo.interfaceClass, 32);
    OSString *nameStr = OSString::withCString(ivars->deviceInfo.productName);
    if (vidNum != nullptr) {
      props->setObject(kHinataPropertyVendorId, vidNum);
      vidNum->release();
    }
    if (pidNum != nullptr) {
      props->setObject(kHinataPropertyProductId, pidNum);
      pidNum->release();
    }
    if (classNum != nullptr) {
      props->setObject(kHinataPropertyInterfaceClass, classNum);
      classNum->release();
    }
    if (nameStr != nullptr) {
      props->setObject(kHinataPropertyProductName, nameStr);
      nameStr->release();
    }
    SetProperties(props);
    props->release();
  }

  ivars->isRunning = true;
  RegisterService();
  HINATA_LOG("Started VID=0x%04x PID=0x%04x (%s) IN=0x%02x OUT=0x%02x",
             ivars->deviceInfo.vendorId, ivars->deviceInfo.productId,
             ivars->deviceInfo.productName, inAddress, outAddress);
  return kIOReturnSuccess;
}

kern_return_t IMPL(HinataUsbDriver, Stop) {
  HINATA_LOG("Stopping driver");
  ivars->isRunning = false;
  ivars->isStreaming = false;
  OSSafeReleaseNULL(ivars->streamingClient);

  if (ivars->inPipe != nullptr) {
    ivars->inPipe->Abort(kIOUSBAbortSynchronous, kIOReturnAborted, this);
  }
  if (ivars->outPipe != nullptr) {
    ivars->outPipe->Abort(kIOUSBAbortSynchronous, kIOReturnAborted, this);
  }
  ivars->readInFlight = false;

  OSSafeReleaseNULL(ivars->readAction);
  OSSafeReleaseNULL(ivars->rxBuffer);
  OSSafeReleaseNULL(ivars->txBuffer);
  OSSafeReleaseNULL(ivars->inPipe);
  OSSafeReleaseNULL(ivars->outPipe);

  if (ivars->interface != nullptr) {
    ivars->interface->Close(this, 0);
    OSSafeReleaseNULL(ivars->interface);
  }

  return Stop(provider, SUPERDISPATCH);
}

kern_return_t IMPL(HinataUsbDriver, NewUserClient) {
  if (userClient == nullptr) {
    return kIOReturnBadArgument;
  }

  IOService *client = nullptr;
  const kern_return_t ret =
      Create(this, "HinataUsbUserClientProperties", &client);
  if (ret != kIOReturnSuccess) {
    HINATA_LOG("IOService::Create(HinataUsbUserClientProperties) failed: 0x%x",
               ret);
    return ret;
  }

  *userClient = OSDynamicCast(IOUserClient, client);
  if (*userClient == nullptr) {
    client->release();
    return kIOReturnError;
  }

  return kIOReturnSuccess;
}

void IMPL(HinataUsbDriver, CompleteRead) {
  ivars->readInFlight = false;

  if (!ivars->isRunning || !ivars->isStreaming) {
    return;
  }

  if (status == kIOReturnSuccess && actualByteCount > 0 &&
      ivars->streamingClient != nullptr && ivars->rxBuffer != nullptr) {
    IOAddressSegment segment = {};
    if (ivars->rxBuffer->GetAddressRange(&segment) == kIOReturnSuccess &&
        segment.address != 0) {
      const uint32_t copyLen =
          actualByteCount > kHinataMaxReportLength
              ? kHinataMaxReportLength
              : actualByteCount;
      ivars->streamingClient->DeliverInputReport(
          reinterpret_cast<const uint8_t *>(segment.address), copyLen);
    }
  } else if (status != kIOReturnSuccess && status != kIOReturnAborted) {
    HINATA_LOG("CompleteRead error: 0x%x", status);
    if (status == kIOReturnNotResponding || status == kIOReturnNoDevice) {
      ivars->isStreaming = false;
      return;
    }
  }

  ScheduleNextReadLocked(ivars);
}

kern_return_t HinataUsbDriver::CopyDeviceInfo(void *outBuffer,
                                              size_t outBufferSize) {
  if (outBuffer == nullptr || outBufferSize < sizeof(HinataUsbDeviceInfo)) {
    return kIOReturnBadArgument;
  }
  memcpy(outBuffer, &ivars->deviceInfo, sizeof(HinataUsbDeviceInfo));
  return kIOReturnSuccess;
}

kern_return_t HinataUsbDriver::SendReport(const uint8_t *bytes,
                                          uint32_t length) {
  if (bytes == nullptr || length == 0 || length > kHinataMaxReportLength) {
    return kIOReturnBadArgument;
  }
  if (ivars->driverQueue == nullptr) {
    return kIOReturnNotReady;
  }

  __block kern_return_t ret = kIOReturnNotReady;
  ivars->driverQueue->DispatchSync(^{
    if (!ivars->isRunning || ivars->outPipe == nullptr ||
        ivars->txBuffer == nullptr) {
      ret = kIOReturnNotReady;
      return;
    }

    IOAddressSegment segment = {};
    ret = ivars->txBuffer->GetAddressRange(&segment);
    if (ret != kIOReturnSuccess || segment.address == 0 ||
        segment.length < length) {
      ret = kIOReturnNoMemory;
      return;
    }

    memcpy(reinterpret_cast<void *>(segment.address), bytes, length);
    uint32_t transferred = 0;
    const uint32_t timeoutMs = ivars->outIsInterrupt ? 0 : kSendTimeoutMs;
    ret = ivars->outPipe->IO(ivars->txBuffer, length, &transferred, timeoutMs);
    if (ret != kIOReturnSuccess) {
      HINATA_LOG("SendReport outPipe->IO(len=%u timeout=%u) failed: 0x%x",
                 length, timeoutMs, ret);
    }
  });
  return ret;
}

kern_return_t HinataUsbDriver::TransferIn(uint8_t *outBytes,
                                          uint32_t maxLength,
                                          uint32_t *outTransferred) {
  if (outBytes == nullptr || outTransferred == nullptr || maxLength == 0 ||
      maxLength > kHinataMaxReportLength) {
    return kIOReturnBadArgument;
  }
  if (ivars->driverQueue == nullptr) {
    return kIOReturnNotReady;
  }

  *outTransferred = 0;
  __block kern_return_t ret = kIOReturnNotReady;
  __block uint32_t transferred = 0;
  ivars->driverQueue->DispatchSync(^{
    if (!ivars->isRunning || ivars->isStreaming || ivars->inPipe == nullptr ||
        ivars->rxBuffer == nullptr) {
      ret = ivars->isStreaming ? kIOReturnBusy : kIOReturnNotReady;
      return;
    }

    const uint32_t timeoutMs = ivars->inIsInterrupt ? 0 : kSendTimeoutMs;
    ret = ivars->inPipe->IO(ivars->rxBuffer, maxLength, &transferred,
                            timeoutMs);
    if (ret != kIOReturnSuccess || transferred == 0) {
      if (ret != kIOReturnSuccess) {
        HINATA_LOG("TransferIn inPipe->IO failed: 0x%x", ret);
      }
      return;
    }

    IOAddressSegment segment = {};
    ret = ivars->rxBuffer->GetAddressRange(&segment);
    if (ret != kIOReturnSuccess || segment.address == 0) {
      ret = kIOReturnNoMemory;
      return;
    }

    if (transferred > maxLength) {
      transferred = maxLength;
    }
    memcpy(outBytes, reinterpret_cast<const void *>(segment.address),
           transferred);
  });

  *outTransferred = transferred;
  return ret;
}

kern_return_t HinataUsbDriver::AttachStreamingClient(
    HinataUsbUserClient *client) {
  if (client == nullptr || ivars->driverQueue == nullptr) {
    return kIOReturnBadArgument;
  }

  __block kern_return_t ret = kIOReturnSuccess;
  ivars->driverQueue->DispatchSync(^{
    if (!ivars->isRunning) {
      ret = kIOReturnNotReady;
      return;
    }

    if (ivars->streamingClient != client) {
      OSSafeReleaseNULL(ivars->streamingClient);
      client->retain();
      ivars->streamingClient = client;
    }
    ivars->isStreaming = true;
    ret = ScheduleNextReadLocked(ivars);
  });
  return ret;
}

void HinataUsbDriver::DetachStreamingClient(HinataUsbUserClient *client) {
  if (client == nullptr || ivars->driverQueue == nullptr) {
    return;
  }

  ivars->driverQueue->DispatchSync(^{
    if (ivars->streamingClient != client) {
      return;
    }

    ivars->isStreaming = false;
    OSSafeReleaseNULL(ivars->streamingClient);
    if (ivars->inPipe != nullptr && ivars->readInFlight) {
      ivars->inPipe->Abort(kIOUSBAbortSynchronous, kIOReturnAborted, this);
      ivars->readInFlight = false;
    }
  });
}
