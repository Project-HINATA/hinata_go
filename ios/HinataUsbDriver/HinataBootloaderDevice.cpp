#include <os/log.h>

#include <DriverKit/IOLib.h>
#include <USBDriverKit/AppleUSBDefinitions.h>
#include <USBDriverKit/AppleUSBDescriptorParsing.h>
#include <USBDriverKit/USBDriverKitDefs.h>

#include "HinataBootloaderDevice.h"

#define HINATA_DEV_LOG(fmt, ...) \
  os_log(OS_LOG_DEFAULT, "HinataBootloaderDevice: " fmt "\n", ##__VA_ARGS__)

struct HinataBootloaderDevice_IVars {
  IOUSBHostDevice *device;
};

bool HinataBootloaderDevice::init() {
  if (!super::init()) {
    return false;
  }
  ivars = IONewZero(HinataBootloaderDevice_IVars, 1);
  return ivars != nullptr;
}

void HinataBootloaderDevice::free() {
  if (ivars != nullptr) {
    OSSafeReleaseNULL(ivars->device);
    IOSafeDeleteNULL(ivars, HinataBootloaderDevice_IVars, 1);
  }
  super::free();
}

kern_return_t IMPL(HinataBootloaderDevice, Start) {
  kern_return_t ret = Start(provider, SUPERDISPATCH);
  if (ret != kIOReturnSuccess) {
    HINATA_DEV_LOG("super::Start failed: 0x%x", ret);
    return ret;
  }

  ivars->device = OSDynamicCast(IOUSBHostDevice, provider);
  if (ivars->device == nullptr) {
    HINATA_DEV_LOG("Provider is not IOUSBHostDevice");
    return kIOReturnBadArgument;
  }
  ivars->device->retain();

  ret = ivars->device->Open(this, 0, 0);
  if (ret != kIOReturnSuccess) {
    HINATA_DEV_LOG("IOUSBHostDevice::Open failed: 0x%x", ret);
    return ret;
  }

  uint8_t configValue = 1;
  const IOUSBConfigurationDescriptor *configDesc =
      ivars->device->CopyConfigurationDescriptor(static_cast<uint8_t>(0));
  if (configDesc != nullptr) {
    if (configDesc->bConfigurationValue != 0) {
      configValue = configDesc->bConfigurationValue;
    }
    IOUSBHostFreeDescriptor(configDesc);
  }

  // Vendor-specific CH55x bootloader devices (bDeviceClass=0xFF) are not
  // automatically configured by AppleUSBHostDevice; select config 1 and match
  // child IOUSBHostInterface nodes for HinataBootloaderDriver.
  ret = ivars->device->SetConfiguration(configValue, true);
  if (ret != kIOReturnSuccess) {
    HINATA_DEV_LOG("SetConfiguration(%u) failed: 0x%x", configValue, ret);
    ivars->device->Close(this, 0);
    return ret;
  }

  RegisterService();
  HINATA_DEV_LOG("Configured bootloader device (config=%u)", configValue);
  return kIOReturnSuccess;
}

kern_return_t IMPL(HinataBootloaderDevice, Stop) {
  HINATA_DEV_LOG("Stopping bootloader device");
  if (ivars != nullptr && ivars->device != nullptr) {
    ivars->device->Close(this, 0);
    OSSafeReleaseNULL(ivars->device);
  }
  return Stop(provider, SUPERDISPATCH);
}
