#!/system/bin/sh
# Outside the stock ROM, the Qualcomm driver reads milos_mot_cam_cts.xml, which lists two cameras.
# This patch makes GetDevicesSettings ignore isRunningWithVendorEnhancedFramework (cbnz to b).
# Setting ro.vendor.qti.va_aosp.support would also work, but GPS, Bluetooth and Wi-Fi read it too.

FEATURE=camera
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

DRIVER=/vendor/lib64/hw/com.qti.chi.override.so
DRIVER_SHA256=c9139ffe6985715efe311aa48cea957fe5413c70aba4e5fc7d9aa0978b1a33ca

# The ROM's rw-system.sh already mounts this copy over the driver.
COPY=/mnt/phh/_vendor_lib64_hw_com.qti.chi.override.so

PATCH_OFFSET=3585572
PATCH_HEX=dfffff17

PROFILES=/vendor/etc/media_profiles_volcano_v1.xml

read_patch() {
  dd if="$COPY" bs=1 skip=$PATCH_OFFSET count=4 2> /dev/null | od -An -tx1 | tr -d ' '
}

[ -f "$COPY" ] || skip "the ROM has no copy of the camera driver"
[ "$(sha256sum < "$COPY" | cut -d' ' -f1)" = "$DRIVER_SHA256" ] || skip "camera driver from another firmware"

printf '\337\377\377\027' | dd of="$COPY" bs=1 seek=$PATCH_OFFSET conv=notrunc 2> /dev/null

# cmp alone is not enough: with the copy mounted, it compares the file with itself.
[ "$(read_patch)" = "$PATCH_HEX" ] || skip "could not patch the camera driver"

if cmp -s "$COPY" "$DRIVER"; then
  log_i "driver patched"
  set_status active
else
  log_w "the ROM did not mount its copy, so the patch has no effect"
  set_status inactive "the ROM did not mount its driver copy"
fi

# The vendor points to media_profiles_vendor.xml, which does not exist. Without a valid file,
# video stops at 352x288.
if [ ! -e "$(getprop media.settings.xml)" ] && [ -f "$PROFILES" ]; then
  resetprop media.settings.xml "$PROFILES"
fi

log_i "video profiles: $(getprop media.settings.xml)"
