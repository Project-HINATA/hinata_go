#include <os/log.h>
#include <string.h>

#include <DriverKit/IODispatchQueue.h>
#include <DriverKit/IOLib.h>
#include <DriverKit/OSAction.h>
#include <DriverKit/OSData.h>

#include "HinataUsbDriver.h"
#include "HinataUsbProtocol.h"
#include "HinataUsbUserClient.h"

#define HINATA_UC_LOG(fmt, ...) \
  os_log(OS_LOG_DEFAULT, "HinataUsbUserClient: " fmt "\n", ##__VA_ARGS__)

struct HinataUsbUserClient_IVars {
  HinataUsbDriver *driver;
  IODispatchQueue *callbackQueue;
  OSAction *inputCallback;
};

bool HinataUsbUserClient::init() {
  if (!super::init()) {
    return false;
  }

  ivars = IONewZero(HinataUsbUserClient_IVars, 1);
  if (ivars == nullptr) {
    return false;
  }

  return true;
}

void HinataUsbUserClient::free() {
  if (ivars != nullptr) {
    OSSafeReleaseNULL(ivars->inputCallback);
    OSSafeReleaseNULL(ivars->callbackQueue);
    OSSafeReleaseNULL(ivars->driver);
    IOSafeDeleteNULL(ivars, HinataUsbUserClient_IVars, 1);
  }
  super::free();
}

kern_return_t IMPL(HinataUsbUserClient, Start) {
  kern_return_t ret = Start(provider, SUPERDISPATCH);
  if (ret != kIOReturnSuccess) {
    return ret;
  }

  ivars->driver = OSDynamicCast(HinataUsbDriver, provider);
  if (ivars->driver == nullptr) {
    HINATA_UC_LOG("Provider is not HinataUsbDriver");
    return kIOReturnBadArgument;
  }
  ivars->driver->retain();

  ret = IODispatchQueue::Create("HinataUsbUserClient.CallbackQueue", 0, 0,
                                &ivars->callbackQueue);
  if (ret != kIOReturnSuccess || ivars->callbackQueue == nullptr) {
    HINATA_UC_LOG("Failed to create callbackQueue: 0x%x", ret);
    return ret != kIOReturnSuccess ? ret : kIOReturnNoResources;
  }

  return kIOReturnSuccess;
}

kern_return_t IMPL(HinataUsbUserClient, Stop) {
  if (ivars->driver != nullptr) {
    ivars->driver->DetachStreamingClient(this);
  }

  if (ivars->callbackQueue != nullptr) {
    ivars->callbackQueue->DispatchSync(^{
      OSSafeReleaseNULL(ivars->inputCallback);
    });
  } else {
    OSSafeReleaseNULL(ivars->inputCallback);
  }

  OSSafeReleaseNULL(ivars->driver);
  return Stop(provider, SUPERDISPATCH);
}

kern_return_t HinataUsbUserClient::ExternalMethod(
    uint64_t selector,
    IOUserClientMethodArguments *arguments,
    const IOUserClientMethodDispatch *dispatch,
    OSObject *target,
    void *reference) {
  if (arguments == nullptr || ivars->driver == nullptr) {
    return kIOReturnBadArgument;
  }

  switch (selector) {
    case kHinataSelectorGetDeviceInfo: {
      if (arguments->structureOutputMaximumSize < sizeof(HinataUsbDeviceInfo)) {
        return kIOReturnBadArgument;
      }
      HinataUsbDeviceInfo info = {};
      const kern_return_t ret =
          ivars->driver->CopyDeviceInfo(&info, sizeof(info));
      if (ret != kIOReturnSuccess) {
        return ret;
      }
      arguments->structureOutput = OSData::withBytes(&info, sizeof(info));
      return arguments->structureOutput != nullptr ? kIOReturnSuccess
                                                   : kIOReturnNoMemory;
    }

    case kHinataSelectorSendReport: {
      if (arguments->structureInput == nullptr) {
        return kIOReturnBadArgument;
      }
      const size_t rawLength = arguments->structureInput->getLength();
      if (rawLength == 0 || rawLength > kHinataMaxReportLength) {
        return kIOReturnBadArgument;
      }
      const auto *bytes = reinterpret_cast<const uint8_t *>(
          arguments->structureInput->getBytesNoCopy());
      return ivars->driver->SendReport(bytes, static_cast<uint32_t>(rawLength));
    }

    case kHinataSelectorStartInputStream: {
      if (arguments->completion == nullptr || ivars->callbackQueue == nullptr) {
        return kIOReturnBadArgument;
      }
      OSAction *action = arguments->completion;
      ivars->callbackQueue->DispatchSync(^{
        OSSafeReleaseNULL(ivars->inputCallback);
        action->retain();
        ivars->inputCallback = action;
      });
      const kern_return_t ret = ivars->driver->AttachStreamingClient(this);
      if (ret != kIOReturnSuccess) {
        ivars->callbackQueue->DispatchSync(^{
          OSSafeReleaseNULL(ivars->inputCallback);
        });
      }
      return ret;
    }

    case kHinataSelectorStopInputStream: {
      ivars->driver->DetachStreamingClient(this);
      if (ivars->callbackQueue != nullptr) {
        ivars->callbackQueue->DispatchSync(^{
          OSSafeReleaseNULL(ivars->inputCallback);
        });
      }
      return kIOReturnSuccess;
    }

    case kHinataSelectorTransferIn: {
      const size_t maxOut = arguments->structureOutputMaximumSize;
      if (maxOut == 0) {
        return kIOReturnBadArgument;
      }
      const uint32_t readLen =
          maxOut > kHinataMaxReportLength ? kHinataMaxReportLength
                                          : static_cast<uint32_t>(maxOut);
      uint8_t buffer[kHinataMaxReportLength] = {0};
      uint32_t transferred = 0;
      const kern_return_t ret =
          ivars->driver->TransferIn(buffer, readLen, &transferred);
      if (ret != kIOReturnSuccess) {
        return ret;
      }
      arguments->structureOutput = OSData::withBytes(buffer, transferred);
      return arguments->structureOutput != nullptr ? kIOReturnSuccess
                                                   : kIOReturnNoMemory;
    }

    default:
      return kIOReturnUnsupported;
  }
}

void HinataUsbUserClient::DeliverInputReport(const uint8_t *bytes,
                                             uint32_t length) {
  if (bytes == nullptr || length == 0 || ivars->callbackQueue == nullptr) {
    return;
  }

  const uint32_t clampedLength =
      length > kHinataMaxReportLength ? kHinataMaxReportLength : length;

  IOUserClientAsyncArgumentsArray scalars = {};
  scalars[0] = clampedLength;
  memcpy(&scalars[1], bytes, clampedLength);
  const uint32_t scalarCount = 1 + ((clampedLength + 7) / 8);
  const uint64_t *scalarsPtr = scalars;

  ivars->callbackQueue->DispatchSync(^{
    if (ivars->inputCallback != nullptr) {
      AsyncCompletion(ivars->inputCallback, kIOReturnSuccess, scalarsPtr,
                      scalarCount);
    }
  });
}
