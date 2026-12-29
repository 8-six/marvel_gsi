#!/system/bin/sh
# Runs early in the boot, where setprop would block.

STATE_DIR=/data/adb/marvel_gsi_fix/state

if [ -e "$STATE_DIR/camera.changed" ]; then
  resetprop -p --delete persist.sys.phh.include_all_cameras
fi

if [ -e "$STATE_DIR/volte.changed" ]; then
  resetprop -p --delete persist.dbg.volte_avail_ovr
fi

rm -rf /data/adb/marvel_gsi_fix
