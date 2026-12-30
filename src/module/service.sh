#!/system/bin/sh

MODDIR=${0%/*}
. "$MODDIR/lib/common.sh"

for FEATURE in $FEATURES; do
  dir=$MODDIR/features/$FEATURE

  if ! is_on "$FEATURE.enabled"; then
    [ -f "$dir/off.sh" ] && sh "$dir/off.sh"
    continue
  fi

  [ -f "$dir/service.sh" ] || continue
  has_legacy_module "$FEATURE" && continue

  sh "$dir/service.sh" &
done

sh "$MODDIR/guard.sh" &

has_pending() {
  for FEATURE in $FEATURES; do
    is_on "$FEATURE.enabled" || continue

    case "$(get_status "$FEATURE")" in
      pending*) return 0 ;;
    esac
  done

  return 1
}

wait_boot

for _ in $(seq 40); do
  has_pending || break
  sleep 3
done

total=0
active=0
failed=
stopped=

for FEATURE in $FEATURES; do
  case "$(get_status "$FEATURE")" in
    off*)
      [ "$(config_get "$FEATURE.enabled")" = auto ] && stopped="$stopped $FEATURE"
      continue
      ;;
    active*) active=$((active + 1)) ;;
    *) failed="$failed $FEATURE" ;;
  esac

  total=$((total + 1))
done

summary="$active of $total fixes active.${failed:+ Check:$failed.}${stopped:+ Turned off after a problem:$stopped.}"
KSU_MODULE=$MODID /data/adb/ksud module config set override.description "$summary" > /dev/null 2>&1
