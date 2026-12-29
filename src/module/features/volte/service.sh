#!/system/bin/sh
# NOT TESTED. Sets the property that TrebleDroid uses to force VoLTE, in place of "Carrier settings
# overrides". The TrebleDroid app may write it during the boot, so wait before checking.

FEATURE=volte
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

PROP=persist.dbg.volte_avail_ovr

require_gsi
wait_boot
sleep "${START_DELAY:-45}"

if [ "$(getprop $PROP)" != 1 ]; then
  setprop $PROP 1
  touch "$STATE_DIR/volte.changed"
fi

if [ "$(getprop $PROP)" = 1 ]; then
  log_i "VoLTE forced"
  set_status active "experimental"
else
  log_e "the property was refused"
  set_status error "the property was refused"
fi
