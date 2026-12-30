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

wait_boot
sleep 60

total=0
active=0
failed=

for FEATURE in $FEATURES; do
  case "$(get_status "$FEATURE")" in
    off) continue ;;
    active*) active=$((active + 1)) ;;
    *) failed="$failed $FEATURE" ;;
  esac

  total=$((total + 1))
done

summary="$active of $total fixes active.${failed:+ Check:$failed.}"
KSU_MODULE=$MODID /data/adb/ksud module config set override.description "$summary" > /dev/null 2>&1
