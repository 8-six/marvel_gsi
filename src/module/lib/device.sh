# People share this output: never print IMEI, phone number, account or serial number.

. "$MODDIR/lib/conflicts.sh"
. "$MODDIR/features/fingerprint/hal.sh"

prop_or_empty() {
  value=$(getprop "$1")
  echo "${value:-(empty)}"
}

network_types() {
  cmd phone get-allowed-network-types-for-users -s "$1" 2>&1 | tail -n 1
}

mem_mb() {
  awk -v key="$1:" '$1 == key { print int($2 / 1024) }' /proc/meminfo
}

device_info() {
  echo "module.version=$(sed -n 's/^version=//p' "$MODDIR/module.prop")"
  echo "module.post_fs_data_seconds=$(cat "$STATE_DIR/post-fs-data.seconds" 2> /dev/null)"

  echo "device.model=$(getprop ro.product.vendor.model)"
  echo "device.android=$(getprop ro.build.version.release)"
  echo "device.patch=$(getprop ro.build.version.security_patch)"
  echo "device.rom=$(getprop ro.build.display.id)"
  echo "device.vendor=$(getprop ro.vendor.build.fingerprint)"
  echo "device.kernel=$(uname -r)"

  if [ "$(sha256_of "$HAL")" = "$HAL_SHA256" ]; then
    echo "device.firmware=tested"
  else
    echo "device.firmware=not tested"
  fi

  echo "network.sim1=$(network_types 0)"
  echo "network.sim2=$(network_types 1)"
  echo "network.ims_qualcomm=$(prop_or_empty persist.sys.phh.ims.caf)"
  echo "network.ims_rom=$(prop_or_empty persist.sys.phh.ims.aosp)"
  echo "network.volte_forced=$(prop_or_empty persist.dbg.volte_avail_ovr)"
  echo "network.rkp_host=$(prop_or_empty remote_provisioning.hostname)"

  echo "memory.total_mb=$(mem_mb MemTotal)"
  echo "memory.available_mb=$(mem_mb MemAvailable)"

  dumpsys battery | awk '
    /^ *level:/ { print "battery.level=" $2 }
    /^ *temperature:/ { print "battery.temperature=" $2 / 10 }
  '

  if grep -q ' /metadata tmpfs' /proc/mounts; then
    echo "warning=/metadata is not formatted: see step 3 of the install guide before rebooting"
  fi

  if getprop | grep -iqE 'spawn.*\[(1|true)\]$'; then
    echo "warning=secure app spawning is on and breaks root"
  fi

  list_conflicts | sed 's/^/warning=/'
}
