#!/bin/bash
# Uso: NDK=/caminho/android-ndk-r27c ./build.sh
# Overlay de tela: so e recompilado com BUILD_TOOLS=/caminho/build-tools/37.0.0 e
# local/framework-res.apk (adb pull /system/framework/framework-res.apk).
set -euo pipefail
cd "$(dirname "$0")"; : "${NDK:?defina NDK}"
CC=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android34-clang
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

mkdir -p fingerprint/module/bin fingerprint/module/mnt
echo 'extern "C" int property_set(const char*,const char*){return 0;}' > "$W/c.cpp" # so para o link
"$CC++" -shared -nostdlib++ -Wl,-soname,libcutils.so -o "$W/libcutils.so" "$W/c.cpp"
"$CC++" -std=c++17 -O2 -Wall -Wextra -fPIC -shared -fvisibility=hidden -fno-exceptions -fno-rtti -fno-threadsafe-statics -nostdlib++ \
  -Wl,-soname,libgf_hal.so -Wl,-z,max-page-size=16384 -Wl,--no-undefined -s fingerprint/src/shim.cpp -o fingerprint/module/bin/libgf_hal.so \
  -L"$W" -Wl,--no-as-needed -lcutils -lbinder_ndk -llog -ldl
"$CC++" -std=c++17 -O2 -Wall -Wextra -Wno-unused-parameter -fPIE -pie -static-libstdc++ -Wl,-z,max-page-size=16384 -s \
  sms/src/atel_ready.cpp -o sms/module/atel_ready -ldl
"$CC" -O2 -Wall -Wextra -s -o tap-wake/module/tapwake tap-wake/src/tapwake.c -landroid -llog

if [ -n "${BUILD_TOOLS:-}" ]; then
  K=local/overlay.jks; P=marvel123 # chave local, sem valor de seguranca
  [ -f $K ] || keytool -genkeypair -keystore $K -alias m -storepass $P -keypass $P -dname CN=marvel-display -keyalg RSA -validity 10000
  J=${ANDROID_JAR:-$(ls -d "$BUILD_TOOLS"/../../platforms/android-37*/android.jar | tail -1)}
  javac -nowarn --release 17 -cp "$J" -d "$W" display/src/Bar.java
  "$BUILD_TOOLS/d8" --release --min-api 34 --lib "$J" --output display/module/bar.jar "$W/Bar.class"
  "$BUILD_TOOLS/aapt2" compile --dir display/overlay/res -o "$W/r.zip"
  "$BUILD_TOOLS/aapt2" link -I local/framework-res.apk --manifest display/overlay/AndroidManifest.xml --min-sdk-version 29 \
    --target-sdk-version 37 -o "$W/u.apk" -R "$W/r.zip" --auto-add-overlay
  "$BUILD_TOOLS/zipalign" -f 4 "$W/u.apk" "$W/a.apk"
  "$BUILD_TOOLS/apksigner" sign --ks $K --ks-pass pass:$P --v4-signing-enabled false --out display/module/MarvelDisplay.apk "$W/a.apk" 2>/dev/null
fi

mkdir -p dist; rm -f dist/*.zip
python3 -I - <<'P'
import os, zipfile
for d, n in (("fingerprint",)*2, ("sms",)*2, ("tap-wake",)*2, ("display",)*2, ("camera",)*2):
    r = f"{d}/module"
    v = dict(l.split("=", 1) for l in open(f"{r}/module.prop").read().splitlines())["version"]
    with zipfile.ZipFile(f"dist/marvel-{n}-{v}.zip", "w", zipfile.ZIP_DEFLATED) as z:
        for b, ds, fs in os.walk(r):
            ds.sort()
            for f in sorted(fs):
                p = os.path.join(b, f)
                i = zipfile.ZipInfo(os.path.relpath(p, r), (2026, 1, 1, 0, 0, 0)) # data fixa: zip reproduzivel
                i.compress_type = zipfile.ZIP_DEFLATED; i.external_attr = 0o100644 << 16
                z.writestr(i, open(p, "rb").read())
P
cd dist; sha256sum -- *.zip | tee SHA256SUMS
