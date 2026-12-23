PREFIX ?= /usr

android_sdk ?=
android_manifest = .pixiewood/android/app/src/main/AndroidManifest.xml

.PHONY: all install uninstall build android android_sign

all: build

build:
	meson setup builddir --prefix=$(PREFIX)
	meson compile -C builddir

install:
	meson install -C builddir

uninstall:
	sudo ninja uninstall -C builddir

# Build an Android APK with pixiewood (gtk-android-builder).
# Needs: pixiewood installed, the Android SDK, meson >= 1.9 and ninja in PATH.
# pixiewood needs the metainfo namespace, but gettext finds no strings with it.
android:
	sed -i 's|<component |<component xmlns="https://specifications.freedesktop.org/metainfo/1.0" |' ./data/io.github.cleomenezesjr.Mando.metainfo.xml.in
	rm -rf subprojects/
	cp -r build-aux/android/subprojects/ .
	rm -rf .pixiewood
	pixiewood prepare $(if $(release),--release,) --sdk=$(android_sdk) ./build-aux/android/pixiewood.xml
	pixiewood generate
	# GTK still reports a focused text field after leaving it, so Android opens the keyboard when the app returns.
	sed -i 's/windowSoftInputMode="adjustResize"/windowSoftInputMode="stateHidden|adjustResize"/' $(android_manifest)
	grep -q 'stateHidden|adjustResize' $(android_manifest)
	# Compressed libraries halve the APK, which IzzyOnDroid limits to 30 MB.
	echo 'android { packaging { jniLibs { useLegacyPackaging = true } } }' >> .pixiewood/android/app/build.gradle
	$(if $(nightly),sed -i 's/versionCode .*/versionCode $(nightly)/; s/versionName "\(.*\)"/versionName "\1-nightly"/' .pixiewood/android/app/build.gradle)
	pixiewood build
	sed -i 's|xmlns="https://specifications.freedesktop.org/metainfo/1.0" ||' ./data/io.github.cleomenezesjr.Mando.metainfo.xml.in

android_sign:
	mkdir -p apks/
	@for apk in .pixiewood/android/app/build/outputs/apk/release/*.apk; do \
		apksigner sign \
			--ks "$(ANDROID_KEYSTORE_LOCATION)" \
			--ks-pass "env:ANDROID_KEYSTORE_KEY" \
			--in "$$apk" \
			--out "apks/$$(basename "$$apk" | sed 's/unsigned/signed/g')"; \
	done
