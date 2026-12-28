#!/system/bin/sh
# Soma o overlay de tela aos da ROM, montando uma copia da pasta de overlays.
D=${0%/*}; L=$D/log.txt; O=/system/product/overlay; T=/mnt/marvel_overlay
say() { echo "$(date '+%F %T') $*" >> "$L"; }
: > "$L"
[ -e /system/bin/qcom-atel-ready ] || { say "ROM sem base TrebleDroid (stock?): inativo"; exit 0; }
[ -d "$O" ] || { say "sem $O: inativo"; exit 0; }
# trava de seguranca: service.sh zera a contagem quando o boot termina
N=$(cat "$D/tries" 2>/dev/null || echo 0)
if [ "$N" -ge 2 ]; then say "2 boots sem concluir: modulo desativado"; touch "$D/disable"; rm -f "$D/tries"; exit 0; fi
echo $((N + 1)) > "$D/tries"
mkdir -p "$T" && mount -t tmpfs -o mode=755 tmpfs "$T" || { say "falha no tmpfs: inativo"; exit 0; }
fail() { say "$1: inativo"; umount "$T"; exit 0; }
cp -a "$O/." "$T/" || fail "falha ao copiar os overlays da ROM"
[ "$(ls "$O" | wc -l)" = "$(ls "$T" | wc -l)" ] || fail "copia incompleta"
cp "$D/MarvelDisplay.apk" "$T/" || fail "falha ao copiar o overlay"
chown -R 0:0 "$T"; chmod 644 "$T/MarvelDisplay.apk"
# sem este contexto o PackageManager nao consegue ler nenhum overlay da pasta
/system/bin/chcon -R u:object_r:system_file:s0 "$T" || fail "falha no SELinux"
mount --bind "$T" "$O" || fail "falha ao montar"
say "montado, $(ls "$O" | wc -l) itens"
