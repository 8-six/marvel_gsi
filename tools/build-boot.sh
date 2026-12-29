#!/usr/bin/env bash
# Replaces the kernel of the stock boot.img with the Wild kernel, which has BakaSU.
#
# Usage: build-boot.sh <boot.img> <AnyKernel3.zip> <Magisk.apk> <output.img>

set -euo pipefail

BOOT=$(realpath "$1")
KERNEL_ZIP=$(realpath "$2")
MAGISK=$(realpath "$3")
OUTPUT=$(realpath "$4")

WORK=$(mktemp -d /tmp/build-boot.XXXXXX)
trap 'rm -rf "/tmp/build-boot.${WORK#/tmp/build-boot.}"' EXIT
cd "$WORK"

unzip -q "$KERNEL_ZIP" Image
unzip -q -j "$MAGISK" lib/x86_64/libmagiskboot.so
chmod +x libmagiskboot.so

./libmagiskboot.so unpack "$BOOT"
mv Image kernel
./libmagiskboot.so repack "$BOOT" "$OUTPUT"

sha256sum "$OUTPUT"
