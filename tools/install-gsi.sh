#!/usr/bin/env bash
# Writes vbmeta without verification, the BakaSU kernel and RestlessOS to slot _a.
#
# Usage: install-gsi.sh <vbmeta.img> <boot with BakaSU> <GSI.img> [check]

. "$(dirname "$0")/common.sh"

VBMETA=${1:?missing vbmeta.img}
BOOT=${2:?missing the boot image with BakaSU}
GSI=${3:?missing the GSI image}

echo "Checking the files..."
sha256sum -c --quiet - << EOF || stop "a file is different from the tested one"
3d45c37b8411b9fb08cdd3d2c5ffc990c38fb62dabc916d0c86b6122477b6ec9  $VBMETA
1bb2c372f9bae2d65d45f933ce736697406da34d617e9f162b2cd8630709c915  $BOOT
6f9042714d439d77ef2a0554e4b3578a75e5e01b5c1eff4a766cce0468811753  $GSI
EOF
echo "The files are correct."

[ "${4:-}" = check ] && exit 0

confirm INSTALL
enter_bootloader

fb --disable-verity --disable-verification flash vbmeta "$VBMETA"
fb flash boot "$BOOT"

fb reboot fastboot
sleep 8
wait_for_fastboot
[ "$(get_var is-userspace)" = yes ] || stop "the phone did not enter fastbootd"

fb flash system "$GSI"

# "fastboot -w" and "erase metadata" leave /metadata without a file system. The ROM then uses a
# tmpfs, the key of /data is lost on power off, and the second boot ends in the recovery.
fb reboot recovery

echo "NOT DONE YET: in the recovery, choose Wipe data/factory reset."
echo "If it shows 'No command', hold the power button and press volume up."
