# The caller must set MODDIR, and also FEATURE to use the log or the status.

MODID=marvel_gsi_fix

DATA_DIR=/data/adb/marvel_gsi_fix
CONFIG_DIR=$DATA_DIR/config
STATE_DIR=$DATA_DIR/state
LOG_DIR=$DATA_DIR/logs

FEATURES="fingerprint display camera sms tap-wake network volte"
OPTIONS="fingerprint.keep_mounts sms.force tap-wake.finger_wake tap-wake.double_tap_sleep"

LEGACY_MODULES="
  fingerprint:marvel_fps_fix
  sms:marvel_sms_fix
  tap-wake:marvel_tap_wake
  display:marvel_display_fix
  camera:marvel_camera_fix
"

MAX_LOG_LINES=200

mkdir -p "$CONFIG_DIR" "$STATE_DIR" "$LOG_DIR"

log_file() {
  echo "$LOG_DIR/$FEATURE.log"
}

log() {
  level=$1
  shift
  echo "$(date '+%m-%d %H:%M:%S') $level/$FEATURE: $*" >> "$(log_file)"
}

log_i() { log I "$@"; }
log_w() { log W "$@"; }
log_e() { log E "$@"; }

log_stream() {
  out=$(log_file)
  written=0

  while IFS= read -r line; do
    echo "$line" >> "$out"
    written=$((written + 1))

    if [ "$written" -ge "$MAX_LOG_LINES" ]; then
      tail -n "$MAX_LOG_LINES" "$out" > "$out.tmp" && mv "$out.tmp" "$out"
      written=0
    fi
  done
}

# One file per key: the features run in parallel and could overwrite a shared file.

config_default() {
  case "$1" in
    display.enabled | volte.enabled | *.keep_mounts | *.force) echo 0 ;;
    *) echo 1 ;;
  esac
}

config_get() {
  if [ -s "$CONFIG_DIR/$1" ]; then
    cat "$CONFIG_DIR/$1"
  else
    config_default "$1"
  fi
}

config_set() {
  echo "$2" > "$CONFIG_DIR/$1"
}

config_unset() {
  rm -f "/data/adb/marvel_gsi_fix/config/$1"
}

is_on() {
  [ "$(config_get "$1")" = 1 ]
}

state_unset() {
  rm -f "/data/adb/marvel_gsi_fix/state/$1"
}

# active, pending, inactive (not for this system), error or off
set_status() {
  echo "$1${2:+: $2}" > "$STATE_DIR/$FEATURE.status"
}

get_status() {
  cat "$STATE_DIR/$1.status" 2> /dev/null || echo "pending: no data yet, reboot"
}

skip() {
  log_i "skipped: $*"
  set_status inactive "$*"
  exit 0
}

# "auto" marks what the module turned off by itself. Updating the module clears it.
turn_off() {
  log_e "turned off: $*"
  set_status off "$*"
  config_set "$FEATURE.enabled" auto
  echo auto > "$STATE_DIR/booted/$FEATURE.enabled"
}

# Added by TrebleDroid
is_gsi() {
  [ -e /system/bin/qcom-atel-ready ]
}

require_gsi() {
  is_gsi || skip "not a TrebleDroid based ROM"
}

wait_boot() {
  until [ "$(getprop sys.boot_completed)" = 1 ]; do
    sleep 3
  done
}

uptime_s() {
  cut -d. -f1 /proc/uptime
}

has_legacy_module() {
  for entry in $LEGACY_MODULES; do
    [ "${entry%%:*}" = "$1" ] || continue

    legacy=/data/adb/modules/${entry#*:}
    [ -d "$legacy" ] && [ ! -e "$legacy/disable" ] && [ ! -e "$legacy/remove" ] && return 0
  done

  return 1
}

boot_guard() {
  tries=$(cat "$STATE_DIR/$FEATURE.tries" 2> /dev/null || echo 0)

  if [ "$tries" -ge 2 ]; then
    boot_guard_clear
    turn_off "2 boots did not finish"
    exit 0
  fi

  echo $((tries + 1)) > "$STATE_DIR/$FEATURE.tries"
}

boot_guard_clear() {
  state_unset "$FEATURE.tries"
}

supervise() {
  crashes=0

  while [ "$crashes" -lt 10 ]; do
    started=$(uptime_s)
    "$@"
    code=$?

    log_i "exited with code $code"
    [ "$code" = 0 ] && return 0

    is_on "$FEATURE.enabled" || return 1
    [ ! -e "$MODDIR/disable" ] || return 1

    [ $(($(uptime_s) - started)) -ge 600 ] && crashes=0
    crashes=$((crashes + 1))
    sleep "${RETRY_DELAY:-10}"
  done

  log_e "gave up"
  set_status error "crashed 10 times in a row"
  return 1
}
