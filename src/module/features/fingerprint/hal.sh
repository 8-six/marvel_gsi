HAL=/vendor/bin/hw/android.hardware.biometrics.fingerprint-service-rbs
HAL_SHA256=53ddd0b5e1ce475e8a99e9401ab1bd3f08a808539455fe176a11b4582cfcad93
HAL_SERVICE=ets_hal

# The same file with one library name, at this offset, replaced by libgf_hal.so.
HAL_PATCH_OFFSET=15399
HAL_PATCHED_SHA256=ea759558fae511ecf8db70cf59be91a06e96e7280cdde302095846075615cdb4

SHIM=/vendor/lib64/libgf_hal.so
AIDL=/vendor/lib64/android.hardware.biometrics.fingerprint-V3-ndk.so

sha256_of() {
  sha256sum "$1" 2> /dev/null | cut -d' ' -f1
}
