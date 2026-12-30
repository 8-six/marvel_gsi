#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/lib/common.sh"

REPO=https://github.com/8-six/marvel_gsi

die() {
  echo "$*" >&2
  exit 1
}

contains() {
  case " $1 " in
    *" $2 "*) return 0 ;;
    *) return 1 ;;
  esac
}

all_keys() {
  for feature in $FEATURES; do
    echo "$feature.enabled"
  done

  for option in $OPTIONS; do
    echo "$option"
  done
}

print_status() {
  echo "version=$(sed -n 's/^version=//p' "$MODDIR/module.prop")"

  for feature in $FEATURES; do
    echo "status.$feature=$(get_status "$feature")"
  done

  # Without subshells, which are slow on the phone. The value can also be "auto", which is off.
  for key in $(all_keys); do
    read_setting "$STATE_DIR/booted" "$key"
    [ "$setting" = 1 ] && booted=on || booted=off

    read_setting "$CONFIG_DIR" "$key"
    [ "$setting" = 1 ] && now=on || now=off

    echo "config.$key=$setting"
    [ "$now" = "$booted" ] || echo "changed=$key"
  done

  [ -d "$STATE_DIR/booted" ] || echo "first_boot=1"
}

set_option() {
  contains "$(all_keys | tr '\n' ' ')" "$1" || die "unknown setting: $1"
  contains "0 1" "$2" || die "the value must be 0 or 1"
  config_set "$1" "$2"
  contains "$LIVE_FEATURES" "${1%.enabled}" && apply_now "${1%.enabled}"
  print_status
}

apply_now() {
  FEATURE=$1
  dir=$MODDIR/features/$1

  if is_on "$1.enabled"; then
    state_unset "$1.status"
    setsid sh "$dir/service.sh" > /dev/null 2>&1 < /dev/null &

    for _ in 1 2 3 4 5 6 7 8 9 10; do
      [ -e "$STATE_DIR/$1.status" ] && break
      sleep 0.2
    done
  else
    sh "$dir/off.sh"
    set_status off
  fi

  mkdir -p "$STATE_DIR/booted"
  config_get "$1.enabled" > "$STATE_DIR/booted/$1.enabled"
}

print_log() {
  contains "$FEATURES all" "$1" || die "unknown fix: $1"

  [ "$1" = all ] && names="$FEATURES guard" || names=$1
  [ "$2" = old ] && suffix=.log.old || suffix=.log

  for name in $names; do
    [ "$1" = all ] && echo "===== $name"
    tail -n "$MAX_LOG_LINES" "$LOG_DIR/$name$suffix" 2> /dev/null
  done
  return 0
}

export_report() {
  file=/sdcard/Download/marvel-gsi-fix-$(date '+%Y%m%d-%H%M%S').txt

  {
    sh "$MODDIR/action.sh"

    for log in "$LOG_DIR"/*; do
      [ -s "$log" ] || continue
      echo
      echo "===== ${log##*/}"
      cat "$log"
    done
  } > "$file" || die "could not write to $file"

  echo "$file"
}

clear_logs() {
  for log in "$LOG_DIR"/*; do
    [ -f "$log" ] && : > "$log"
  done
}

unlock_network() {
  is_on network.enabled || die "the network fix is off"

  state_unset network.done.0
  state_unset network.done.1
  START_DELAY=0 sh "$MODDIR/features/network/service.sh"
  get_status network
}

restore_defaults() {
  for key in $(all_keys); do
    config_unset "$key"
  done

  for feature in $LIVE_FEATURES; do
    apply_now "$feature"
  done
}

# Prints <role>.<light or dark>=#rrggbb for the Material You colors, with the names of Material 3.
print_colors() {
  for role in primary on_primary primary_container on_primary_container secondary_container \
    on_secondary_container error error_container on_error_container surface surface_container \
    surface_container_high surface_container_highest on_surface on_surface_variant outline \
    outline_variant inverse_surface inverse_on_surface; do
    for mode in light dark; do
      print_color "$role" "$mode" &
    done
  done

  wait
}

print_color() {
  value=$(cmd overlay lookup android "android:color/system_$1_$2" 2> /dev/null)
  value=${value##*#ff}
  [ ${#value} = 6 ] || return 0

  name=$(echo "$1" | awk -F_ '{ for (i = 2; i <= NF; i++) $i = toupper(substr($i, 1, 1)) substr($i, 2) } 1' OFS=)
  echo "$name.$2=#$value"
}

open_page() {
  case "$1" in
    source) url=$REPO ;;
    releases) url=$REPO/releases ;;
    *) die "unknown page: $1" ;;
  esac

  am start -a android.intent.action.VIEW -d "$url" > /dev/null
}

case "$1" in
  status) print_status ;;
  device) . "$MODDIR/lib/device.sh" && device_info ;;
  set) set_option "$2" "$3" ;;
  log) print_log "$2" "$3" ;;
  colors) print_colors ;;
  report) sh "$MODDIR/action.sh" ;;
  export) export_report ;;
  clear-logs) clear_logs ;;
  unlock-network) unlock_network ;;
  restore-defaults) restore_defaults ;;
  open) open_page "$2" ;;
  reboot) /system/bin/svc power reboot ;; # busybox has an unrelated svc
  *) die "unknown command: $1" ;;
esac
