set -euo pipefail

FASTBOOT=${FASTBOOT:-fastboot}
ADB=${ADB:-adb}

stop() {
  echo "STOPPED: $*. Do not turn off or reboot the phone before you understand the error." >&2
  exit 1
}

trap 'stop "a command failed (line $LINENO)"' ERR

count_lines() {
  printf '%s' "$1" | grep -c . || true
}

wait_for_fastboot() {
  for _ in $(seq 45); do
    DEVICE=$(timeout 5 "$FASTBOOT" devices | awk '$2 ~ /^fastboot/ { print $1 }' || true)
    [ "$(count_lines "$DEVICE")" = 1 ] && return 0
    sleep 2
  done

  stop "exactly one phone in fastboot mode is required"
}

fb() {
  "$FASTBOOT" -s "$DEVICE" "$@" < /dev/null
}

get_var() {
  { timeout 10 "$FASTBOOT" -s "$DEVICE" getvar "$1" 2>&1 || true; } |
    sed -n "s/^$1: *//p" | head -1 | tr -d '\r'
}

enter_bootloader() {
  local usb product slot state

  usb=$(timeout 10 "$ADB" devices -l | awk '/ usb:/ && $2 == "device" { print $1 }' || true)
  [ "$(count_lines "$usb")" -le 1 ] || stop "more than one phone on USB"

  if [ -n "$usb" ]; then
    "$ADB" -s "$usb" reboot bootloader
  fi
  wait_for_fastboot

  product=$(get_var product)
  slot=$(get_var current-slot)
  state=$(get_var securestate)
  echo "product=$product slot=$slot state=$state"

  [ "$product" = marvel ] || stop "this phone is not a marvel"
  [ "${slot#_}" = a ] || stop "the active slot is not a"
  [[ "$state" =~ ^flashing_unlocked(:|$) ]] || stop "the bootloader is locked"
}

confirm() {
  local answer

  read -r -p "This ERASES ALL DATA. Type $1 to continue: " answer

  if [ "$answer" != "$1" ]; then
    echo "Canceled. Nothing was written."
    exit 0
  fi
}
