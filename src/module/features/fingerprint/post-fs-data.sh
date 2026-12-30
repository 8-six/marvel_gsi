#!/system/bin/sh
# Makes the fingerprint service load libgf_hal.so (src/native/fingerprint).

FEATURE=fingerprint
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/fingerprint/hal.sh"

state_unset fingerprint.mounted

require_gsi

[ "$(sha256_of "$HAL")" = "$HAL_SHA256" ] || skip "fingerprint driver from another firmware"
grep -q AIBinder_Class_define "$AIDL" || skip "incompatible fingerprint library"
[ "$(cat /mnt/vendor/persist/fps/vendor_id)" = egis ] || skip "the sensor is not from Egis"

mount_driver || skip "could not mount the driver"

touch "$STATE_DIR/fingerprint.mounted"
log_i "driver mounted"
set_status pending "waiting for the boot"
