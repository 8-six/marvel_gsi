#!/system/bin/sh
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/dc-dimming/panel.sh"

# In a boot, it is already off.
[ "$(getprop sys.boot_completed)" = 1 ] || exit 0
[ -e "$PANEL_STATE" ] && set_dc 0
