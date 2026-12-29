#!/usr/bin/env bash
# Writes firmware 36-31-2 to slot _a and erases the data.
# Left out of Motorola's sequence: gpt.bin, bootloader.img and "oem config unset".
#
# Usage: restore-stock.sh <extracted firmware folder> [check]

. "$(dirname "$0")/common.sh"

cd "${1:?missing the extracted firmware folder}" || stop "folder not found"

PARTITIONS=(
  vbmeta:vbmeta.img
  vbmeta_system:vbmeta_system.img
  radio:radio.img
  bluetooth:BTFM.bin
  dsp:dspso.bin
  logo:logo.bin
  boot:boot.img
  init_boot:init_boot.img
  vendor_boot:vendor_boot.img
  dtbo:dtbo.img
  recovery:recovery.img
  pvmfw:pvmfw.img
)
ERASE=(apdp apdpb debug_token carrier userdata metadata ddr)
SUPER_CHUNKS=26

grep -q 'A171SWEH.36-31-2 ' flashfile.xml &&
  grep -q 'phone_model model="marvel_g"' flashfile.xml ||
  stop "this is not firmware 36-31-2 for marvel_g"

echo "Checking the firmware..."
checksums=$(
  grep -oE 'MD5="[0-9a-f]{32}" filename="[^"]+" operation="flash"' flashfile.xml |
    sed -E 's/MD5="([0-9a-f]+)" filename="([^"]+)".*/\1  \2/'
)
[ "$(wc -l <<< "$checksums")" = 40 ] || stop "the file list is incomplete"
md5sum -c --quiet - <<< "$checksums" || stop "a firmware file is corrupted"
echo "The firmware is correct."

[ "${2:-}" = check ] && exit 0

confirm ERASE
enter_bootloader

fb oem fb_mode_set

for entry in "${PARTITIONS[@]}"; do
  fb flash "${entry%%:*}" "${entry#*:}"
done

for i in $(seq 0 $((SUPER_CHUNKS - 1))); do
  echo "super $((i + 1))/$SUPER_CHUNKS"
  fb flash super "super.img_sparsechunk.$i"
done

for partition in "${ERASE[@]}"; do
  fb erase "$partition"
done

fb oem fb_mode_clear
fb reboot

echo "DONE. The first boot takes a few minutes."
