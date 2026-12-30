#!/system/bin/sh
# Also runs on uninstall, early in the boot, where setprop would block.

MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

[ -e "$STATE_DIR/camera.changed" ] || exit 0

resetprop -p --delete persist.sys.phh.include_all_cameras
state_unset camera.changed
