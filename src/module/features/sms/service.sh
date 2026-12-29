#!/system/bin/sh

FEATURE=sms
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

INTERFACE=vendor.qti.hardware.radio.qcrilhook.IQtiOemHook
ROM_HELPER=/system/bin/qcom-atel-ready

run_helper() {
  "$MODDIR/features/sms/atel_ready" oemhook0 oemhook1 >> "$(log_file)" 2>&1
}

if ! is_on sms.force; then
  require_gsi

  if grep -q "$INTERFACE" "$ROM_HELPER" 2> /dev/null; then
    log_i "the ROM already has this fix"
    set_status active "already fixed by the ROM"
    exit 0
  fi
fi

wait_boot
log_i "starting"
set_status active

# The helper ends with code 0 only when no SIM slot has the interface.
if supervise run_helper; then
  log_w "no SIM slot has the modem interface"
  set_status inactive "modem interface not found"
fi
