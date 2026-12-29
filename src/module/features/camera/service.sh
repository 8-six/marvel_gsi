#!/system/bin/sh
# Same switch as TrebleDroid Settings > Misc features > Expose Aux cameras.

FEATURE=camera
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

PROP=persist.sys.phh.include_all_cameras

is_gsi || exit 0
wait_boot

# Set it only once, so the user can still turn it off.
if [ "$(getprop $PROP)" != true ] && [ ! -e "$STATE_DIR/camera.changed" ]; then
  setprop $PROP true
  touch "$STATE_DIR/camera.changed"
  log_i "auxiliary cameras on, starting from the next boot"
fi
