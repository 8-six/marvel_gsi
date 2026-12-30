MODULE  := src/module
NATIVE  := src/native
BUILD   := build
STAGE   := $(BUILD)/module
DIST    := dist

VERSION      := $(shell sed -n 's/^version=//p' $(MODULE)/module.prop)
VERSION_CODE := $(shell sed -n 's/^versionCode=//p' $(MODULE)/module.prop)
ZIP          := marvel-gsi-fix-$(VERSION).zip
RELEASES     := https://github.com/8-six/marvel_gsi_fix/releases/latest/download

MODULE_FILES := $(shell find $(MODULE) -type f)
SCRIPTS      := $(shell find src tests tools -name '*.sh')
NATIVE_FILES := $(shell find $(NATIVE) -name '*.c' -o -name '*.cpp')

NDK_BIN := $(NDK)/toolchains/llvm/prebuilt/linux-x86_64/bin
CC      := $(NDK_BIN)/aarch64-linux-android34-clang
CXX     := $(CC)++

WARNINGS := -Wall -Wextra -Wno-unused-parameter
CFLAGS   := -O2 $(WARNINGS)
CXXFLAGS := -std=c++17 -O2 $(WARNINGS)
LDFLAGS  := -s -Wl,-z,max-page-size=16384

SHIM      := $(BUILD)/libgf_hal.so
SMS       := $(BUILD)/atel_ready
TAPWAKE   := $(BUILD)/tapwake
TOUCHRATE := $(BUILD)/touchrate
GESTURES  := $(BUILD)/motogestures
BINARIES  := $(SHIM) $(SMS) $(TAPWAKE) $(TOUCHRATE) $(GESTURES)

.PHONY: all
all: $(DIST)/$(ZIP) ## Build the zip (needs NDK=/path/to/android-ndk-r27c)

# Fixed dates, modes and order make the zip reproducible.
$(DIST)/$(ZIP): $(MODULE_FILES) $(BINARIES)
	rm -rf build/module
	mkdir -p $(STAGE) $(DIST)
	cp -r $(MODULE)/. $(STAGE)
	cp $(SHIM) $(STAGE)/features/fingerprint/
	cp $(SMS) $(STAGE)/features/sms/
	cp $(TAPWAKE) $(STAGE)/features/tap-wake/
	cp $(TOUCHRATE) $(STAGE)/features/refresh-rate/
	cp $(GESTURES) $(STAGE)/features/gestures/
	find $(STAGE) -type f -exec chmod 644 {} +
	find $(STAGE) -exec touch -d '2026-01-01 00:00:00 UTC' {} +
	rm -f $@
	cd $(STAGE) && find . -type f | sed 's|^\./||' | LC_ALL=C sort | TZ=UTC zip -q -X -9 -@ $(abspath $@)
	cd $(DIST) && sha256sum $(ZIP) | tee SHA256SUMS

.PHONY: update-json
update-json: ## Write the file that managers read to find updates
	mkdir -p $(DIST)
	printf '{\n  "version": "%s",\n  "versionCode": %s,\n  "zipUrl": "%s",\n  "changelog": "%s"\n}\n' \
		"$(VERSION)" "$(VERSION_CODE)" "$(RELEASES)/$(ZIP)" "$(RELEASES)/CHANGELOG.md" > $(DIST)/update.json
	cp CHANGELOG.md $(DIST)/

.PHONY: native
native: $(BINARIES) ## Build only the native code

$(BINARIES): | check-ndk

.PHONY: check-ndk
check-ndk:
	@test -x "$(CC)" || { echo "Set NDK=/path/to/android-ndk-r27c"; exit 1; }

# The service expects libgf_hal.so to load libcutils.so. This stub is only used for linking.
$(BUILD)/libcutils.so:
	mkdir -p $(BUILD)
	echo 'int property_set(const char *key, const char *value) { return 0; }' \
		| $(CC) -w -shared -Wl,-soname,libcutils.so -o $@ -x c -

$(SHIM): $(NATIVE)/fingerprint/shim.cpp $(BUILD)/libcutils.so
	$(CXX) $(CXXFLAGS) -fPIC -shared -fvisibility=hidden -fno-exceptions -fno-rtti \
		-fno-threadsafe-statics -nostdlib++ $(LDFLAGS) -Wl,-soname,libgf_hal.so -Wl,--no-undefined \
		-o $@ $< -L$(BUILD) -Wl,--no-as-needed -lcutils -lbinder_ndk -llog -ldl

$(SMS): $(NATIVE)/sms/atel_ready.cpp
	mkdir -p $(BUILD)
	$(CXX) $(CXXFLAGS) -fPIE -pie -static-libstdc++ $(LDFLAGS) -o $@ $< -ldl

$(TAPWAKE): $(NATIVE)/tap-wake/tapwake.c
	mkdir -p $(BUILD)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $< -landroid -llog

$(TOUCHRATE): $(NATIVE)/refresh-rate/touchrate.c
	mkdir -p $(BUILD)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $< -lbinder_ndk -ldl

$(GESTURES): $(NATIVE)/gestures/motogestures.c
	mkdir -p $(BUILD)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $< -landroid

# The overlay needs a file from the phone: adb pull /system/framework/framework-res.apk local/

BUILD_TOOLS ?= $(lastword $(sort $(wildcard $(ANDROID_HOME)/build-tools/*)))
ANDROID_JAR ?= $(lastword $(sort $(wildcard $(ANDROID_HOME)/platforms/android-37*/android.jar)))

DISPLAY  := $(MODULE)/features/display
KEYSTORE := local/overlay.jks
# Local key, with no security value
KEY_PASS := marvel123

# $(1): source file, $(2): jar
define build_jar
	javac -nowarn --release 17 -cp $(ANDROID_JAR) -d $(BUILD)/java $(1)
	$(BUILD_TOOLS)/d8 --release --min-api 34 --lib $(ANDROID_JAR) --output $(2) \
		$(BUILD)/java/$(basename $(notdir $(1))).class
endef

.PHONY: jars
jars: ## Rebuild the Java helpers (needs ANDROID_HOME)
	mkdir -p $(BUILD)/java
	$(call build_jar,src/display/Bar.java,$(DISPLAY)/bar.jar)
	$(call build_jar,src/network/AllowNetworks.java,$(MODULE)/features/network/networks.jar)
	$(call build_jar,src/gestures/Torch.java,$(MODULE)/features/gestures/torch.jar)

$(KEYSTORE):
	mkdir -p local
	keytool -genkeypair -keystore $@ -alias marvel -storepass $(KEY_PASS) -keypass $(KEY_PASS) \
		-dname CN=marvel-display -keyalg RSA -validity 10000

# $(1): name of the APK, $(2): source folder, $(3): options of aapt2 link
define build_overlay
	$(BUILD_TOOLS)/aapt2 compile --dir $(2)/res -o $(BUILD)/$(1)-res.zip
	$(BUILD_TOOLS)/aapt2 link -I local/framework-res.apk --manifest $(2)/AndroidManifest.xml \
		--min-sdk-version 29 --target-sdk-version 37 --auto-add-overlay $(3) \
		-R $(BUILD)/$(1)-res.zip -o $(BUILD)/$(1)-unsigned.apk
	$(BUILD_TOOLS)/zipalign -f 4 $(BUILD)/$(1)-unsigned.apk $(BUILD)/$(1)-aligned.apk
	$(BUILD_TOOLS)/apksigner sign --ks $(KEYSTORE) --ks-pass pass:$(KEY_PASS) --v4-signing-enabled false \
		--out $(DISPLAY)/$(1).apk $(BUILD)/$(1)-aligned.apk
endef

# The ids in stable-ids.txt do not exist in the file of the ROM. If a root app removes the mount from
# SystemUI, Android does not find them and uses the original style.
.PHONY: overlay
overlay: $(KEYSTORE) ## Rebuild the display overlays (needs ANDROID_HOME and local/framework-res.apk)
	mkdir -p $(BUILD)
	$(call build_overlay,MarvelDisplay,src/display/screen)
	$(call build_overlay,MarvelPrompt,src/display/prompt,--stable-ids src/display/prompt/stable-ids.txt)

.PHONY: test
test: test-module test-shim ## Run all tests

.PHONY: test-module
test-module: $(DIST)/$(ZIP) ## Test the module scripts (needs busybox, not root)
	tests/module.sh $(DIST)/$(ZIP)

SYSROOT_INCLUDE := $(NDK)/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/include

.PHONY: test-shim
test-shim: | check-ndk ## Test the fingerprint library with a fake panel
	mkdir -p $(BUILD)/test/include
	ln -sfn $(SYSROOT_INCLUDE)/android $(BUILD)/test/include/android
	c++ -std=c++17 -O1 -shared -fPIC -Wl,-soname,libbinder_ndk.so -o $(BUILD)/test/libbinder_ndk.so \
		$(NATIVE)/fingerprint/tests/binder_mock.cpp
	c++ -std=c++17 -O1 -w -DHBM_MAX_MS=300 -D__ANDROID_API__=34 '-D__INTRODUCED_IN(x)=' -I$(BUILD)/test/include \
		-o $(BUILD)/test/shim_test $(NATIVE)/fingerprint/shim.cpp $(NATIVE)/fingerprint/tests/shim_test.cpp \
		-L$(BUILD)/test -lbinder_ndk -ldl -lpthread -Wl,-rpath,'$$ORIGIN'
	$(BUILD)/test/shim_test

.PHONY: test-webui
test-webui: $(DIST)/$(ZIP) ## Test the settings screen and save screenshots (needs playwright)
	node tests/webui.js $(DIST)/$(ZIP) $(BUILD)/screenshots

.PHONY: lint
lint: ## Check the scripts and the formatting (needs shellcheck, shfmt and clang-format)
	shellcheck --severity=warning --exclude=SC1090,SC1091,SC2034,SC2148,SC2154,SC3043 $(SCRIPTS)
	shfmt -d $(SCRIPTS)
	clang-format --dry-run --Werror $(NATIVE_FILES)

.PHONY: format
format: ## Format the scripts and the native code
	shfmt -w $(SCRIPTS)
	clang-format -i $(NATIVE_FILES)

.PHONY: install
install: $(DIST)/$(ZIP) ## Install on the phone over adb (the shell needs root)
	adb push $(DIST)/$(ZIP) /data/local/tmp/
	adb shell "su -c '/data/adb/ksud module install /data/local/tmp/$(ZIP)'"

.PHONY: clean
clean: ## Remove build/ and dist/
	rm -rf build dist

.PHONY: help
help: ## Show this list
	@awk -F ':.*## ' '/^[a-z-]+:.*## / { printf "  %-14s %s\n", $$1, $$2 }' Makefile
