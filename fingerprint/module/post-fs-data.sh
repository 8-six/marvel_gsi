#!/system/bin/sh
D=${0%/*}; L=$D/log.txt; . "$D/common.sh"
say() { echo "$(date '+%F %T') $*" >> "$L"; }
: > "$L"; rm -f "$D/active"
[ -e "${GSI_MARK:-/system/bin/qcom-atel-ready}" ] || { say "ROM sem base TrebleDroid (stock?): inativo"; exit 0; }
# trava de seguranca: service.sh zera a contagem quando o boot termina
N=$(cat "$D/tries" 2>/dev/null || echo 0)
if [ "$N" -ge 2 ]; then say "2 boots sem concluir: modulo desativado"; touch "$D/disable"; rm -f "$D/tries"; exit 0; fi
echo $((N + 1)) > "$D/tries"
[ "$(sha $HAL)" = "$HAL_SHA" ] || { say "driver mudou (firmware nova?): inativo"; exit 0; }
[ "$(cat ${PERSIST_ID:-/mnt/vendor/persist/fps/vendor_id})" = egis ] || { say "sensor nao e Egis: inativo"; exit 0; }
T=$D/mnt
# tmpfs: /data e nosuid, o que impediria a troca de dominio SELinux ao iniciar o servico
mount -t tmpfs -o mode=755 tmpfs "$T" || { say "falha no tmpfs"; exit 0; }
cp "$HAL" "$T/hal" && printf libgf_hal.so | dd of="$T/hal" bs=1 seek=$OFF conv=notrunc 2>/dev/null
[ "$(sha $T/hal)" = "$NEW_SHA" ] || { say "adaptacao do driver falhou: inativo"; umount "$T"; exit 0; }
cp "$D/bin/libgf_hal.so" "$T/lib"
chown 0:2000 "$T/hal"; chmod 755 "$T/hal"; chown 0:0 "$T/lib"; chmod 644 "$T/lib"
# no boot o KernelSU usa busybox, cujo stat nao conhece %C: usar as ferramentas do Android
S=${TOYBOX:-/system/bin}
$S/chcon "$($S/stat -c %C $HAL)" "$T/hal" && $S/chcon "$($S/stat -c %C $LIB)" "$T/lib" || { say "falha no SELinux: inativo"; umount "$T"; exit 0; }
mount --bind "$T/lib" "$LIB" || { say "falha ao montar lib"; umount "$T"; exit 0; }
mount --bind "$T/hal" "$HAL" || { say "falha ao montar driver"; umount "$LIB"; umount "$T"; exit 0; }
touch "$D/active"; say "montado"
