#!/system/bin/sh

MODDIR=${0%/*}

for script in "$MODDIR"/features/*/off.sh; do
  sh "$script"
done

rm -rf /data/adb/marvel_gsi_fix
