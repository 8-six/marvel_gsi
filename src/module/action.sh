#!/system/bin/sh

MODDIR=${0%/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/lib/device.sh"

info=$(device_info)

print_group() {
  echo
  echo "$1"
  echo "$info" | sed -n "s/^$2\.\([a-z0-9_]*\)=/  \1: /p"
}

echo "Marvel GSI Fix"

echo
echo "Fixes"
for feature in $FEATURES; do
  echo "  $feature: $(get_status "$feature")"
done

print_group "Module" module
print_group "Device" device
print_group "Network" network
print_group "Memory" memory
print_group "Battery" battery

echo
echo "Warnings"
warnings=$(echo "$info" | sed -n 's/^warning=/  /p')
echo "${warnings:-  none}"

echo
echo "Logs: $LOG_DIR"
