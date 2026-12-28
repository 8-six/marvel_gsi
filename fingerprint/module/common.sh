HAL=/vendor/bin/hw/android.hardware.biometrics.fingerprint-service-rbs
LIB=/vendor/lib64/libgf_hal.so
V3=/vendor/lib64/android.hardware.biometrics.fingerprint-V3-ndk.so
HAL_SHA=53ddd0b5e1ce475e8a99e9401ab1bd3f08a808539455fe176a11b4582cfcad93
NEW_SHA=ea759558fae511ecf8db70cf59be91a06e96e7280cdde302095846075615cdb4
OFF=15399
sha() { sha256sum < "$1" | cut -d' ' -f1; }
