#!/system/bin/sh
# Also runs on uninstall, early in the boot, where setprop would block.

MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

[ -e "$STATE_DIR/volte.changed" ] || exit 0

resetprop -p --delete persist.dbg.volte_avail_ovr
state_unset volte.changed
