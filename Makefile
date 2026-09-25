PREFIX ?= /usr

android_sdk ?=
android_studio ?=

.PHONY: all install uninstall build android android_sign

all: build

build:
	meson setup builddir --prefix=$(PREFIX)
	meson compile -C builddir

install:
	meson install -C builddir

uninstall:
	sudo ninja uninstall -C builddir

# Experimental: build an Android APK with pixiewood (gtk-android-builder).
# Needs: pixiewood installed, Android SDK (+ android_studio dir, e.g. mini-studio),
# meson >= 1.9 and ninja in PATH.
android:
	rm -rf subprojects/
	cp -r build-aux/android/subprojects/ .
	rm -rf .pixiewood
	pixiewood prepare $(if $(release),--release,) --android-studio=$(android_studio) --sdk=$(android_sdk) ./build-aux/android/pixiewood.xml
	pixiewood generate
	pixiewood build

android_sign:
	mkdir -p apks/
	@for apk in .pixiewood/android/app/build/outputs/apk/release/*.apk; do \
		apksigner sign \
			--ks "$(ANDROID_KEYSTORE_LOCATION)" \
			--ks-pass "env:ANDROID_KEYSTORE_KEY" \
			--in "$$apk" \
			--out "apks/$$(basename "$$apk" | sed 's/unsigned/signed/g')"; \
	done
