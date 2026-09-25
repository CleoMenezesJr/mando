# WebOS Remote

Control an LG WebOS TV from your GNOME desktop — or from an Android phone, with
the experimental GTK Android build.

A GTK 4 / libadwaita remote control that speaks the TV's own SSAP WebSocket
protocol directly, over the local network. No cloud, no account, no telemetry.

![GNOME 51](https://img.shields.io/badge/runtime-GNOME%2051-4a86cf)
![License](https://img.shields.io/badge/license-GPL--3.0-blue)

## Features

- Pair once; the TV remembers the app afterwards
- Volume (slider + mute), channels, media transport controls
- Navigation pad, Back and Home via the TV pointer socket
- App grid with real icons; launch anything
- Type text on the TV (focus a field there first)
- Power off; power on with Wake-on-LAN
- SSDP discovery so you don't have to type the IP

## Requirements

- An LG TV running webOS 3.0+ on the same network
- For power-on: enable *Mobile TV On / Turn on via Wi-Fi*
  (General → Devices → TV Management) on the TV

## Flatpak

```sh
# Build and install locally (requires org.gnome.Sdk//51 and flatpak-builder,
# e.g. via the org.flatpak.Builder app)
flatpak run --command=flatpak-builder org.flatpak.Builder \
    --user --install --force-clean build io.github.cleomenezesjr.WebOSRemote.yml

# Run
flatpak run io.github.cleomenezesjr.WebOSRemote
```

Or build from source:

```sh
meson setup build --prefix=/usr
meson compile -C build
sudo meson install -C build
```

## Android (experimental)

Uses [pixiewood](https://github.com/sp1ritCS/gtk-android-builder)
(`gtk-android-builder`) to cross-compile GTK + libadwaita + libsoup to
Android, the same way [Tuba](https://github.com/GeopJr/Tuba) does. See
`.github/workflows/android.yml` (builds on CI) or, locally:

```sh
make android android_studio=<mini-studio checkout> android_sdk="$ANDROID_HOME" release=1
```

Requirements: pixiewood installed, Android SDK, meson ≥ 1.9.

## CI

- `.github/workflows/flatpak.yml` — builds the Flatpak for x86_64 and aarch64
  on every push/PR and uploads the bundle.
- `.github/workflows/android.yml` — experimental unsigned APK build.

## Troubleshooting

- **No pairing prompt**: check the IP and that *LG Connect Apps* is enabled.
- **Connects then drops**: another remote app (e.g. a phone app) may be holding
  the session; close it or use *Forget Pairing* and pair again.
- **Wake doesn't work**: enable *Mobile TV On* on the TV; wired Ethernet is the
  most reliable.
- **Cursor buttons do nothing**: the pointer socket needs a reconnect after
  the TV sleeps; reconnect the app.

## License

GPL-3.0-or-later. Not affiliated with or endorsed by LG Electronics.
