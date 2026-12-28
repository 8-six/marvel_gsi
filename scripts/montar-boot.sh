#!/usr/bin/env bash
# Troca o kernel do boot.img original pelo do Wild com BakaSU. Não acessa o celular.
# Uso: montar-boot.sh <boot.img> <AnyKernel3.zip> <Magisk.apk> <saida.img>
set -euo pipefail
B=$(realpath "$1"); K=$(realpath "$2"); M=$(realpath "$3"); O=$(realpath "$4"); T=$(mktemp -d); trap 'cd /; rm -rf "$T"' EXIT; cd "$T"
unzip -q "$K" Image; unzip -q -j "$M" lib/x86_64/libmagiskboot.so; chmod +x libmagiskboot.so
./libmagiskboot.so unpack "$B"; mv Image kernel; ./libmagiskboot.so repack "$B" "$O"; sha256sum "$O"
