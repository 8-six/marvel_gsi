#!/system/bin/sh
# Android only uses the network types that both of its filters allow.
#
# - The one of the preferred network type is changed once per SIM slot, so a later choice by the user
#   is kept.
# - The one of the "Allow 2G" switch is checked on every boot. No setting shows that it blocks 4G.

FEATURE=network
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

ALLOWED_TYPES=10001001000000000100 # NR, LTE, GSM and UMTS

sim_state() {
  getprop gsm.sim.state | cut -d, -f$(($1 + 1))
}

# Prints nothing if the phone service refuses the change.
fix_2g_filter() {
  sim="SIM $(($1 + 1))"
  filter=$(CLASSPATH=$MODDIR/features/network/networks.jar app_process / AllowNetworks "$1" 2> /dev/null)

  case "$filter" in
    none) ;;
    [0-9]*' '[0-9]*)
      [ "${filter% *}" = "${filter#* }" ] || log_i "$sim: the 2G switch was blocking 4G and 5G, fixed"
      ;;
    *)
      log_e "$sim: could not check the filter of the 2G switch"
      return 1
      ;;
  esac
}

unlock_slot() {
  slot=$1
  sim="SIM $((slot + 1))"
  types=$(cmd phone get-allowed-network-types-for-users -s "$slot" 2> /dev/null | tail -n 1)

  case "$types" in
    *'|'* | GSM | UMTS | LTE | NR) ;;
    *)
      log_i "$sim: no answer"
      # A slow or locked SIM may also not answer.
      [ "$(sim_state "$slot")" = ABSENT ] && state_unset "network.done.$slot"
      return 0
      ;;
  esac

  if [ -e "$STATE_DIR/network.done.$slot" ]; then
    log_i "$sim: $types, left as is"
    return 0
  fi

  case "|$types|" in
    *'|LTE|'*'|NR|'* | *'|NR|'*'|LTE|'*)
      log_i "$sim: $types, already allowed"
      ;;
    *)
      if ! cmd phone set-allowed-network-types-for-users -s "$slot" $ALLOWED_TYPES >> "$(log_file)" 2>&1; then
        log_e "$sim: could not change $types"
        return 1
      fi

      log_i "$sim: was $types, 4G and 5G allowed"
      ;;
  esac

  touch "$STATE_DIR/network.done.$slot"
}

require_gsi
wait_boot
sleep "${START_DELAY:-45}" # SIM cards take a while to show up

failed=

for slot in 0 1; do
  unlock_slot "$slot" || failed=1
  fix_2g_filter "$slot" || failed=1
done

if [ -n "$failed" ]; then
  set_status error "the phone service refused the change"
else
  set_status active
fi
