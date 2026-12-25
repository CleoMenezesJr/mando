# Mando

Mando is an app for GNOME and Android that controls your LG webOS TV. It
talks to the TV over your local network, so you need no LG account and no cloud
service. It collects no data.

![GNOME 51](https://img.shields.io/badge/runtime-GNOME%2051-4a86cf)
![License](https://img.shields.io/badge/license-GPL--3.0-blue)

## Features

- Find TVs on your network and pair once
- Change volume and channel, mute, play, pause and seek
- Hold a volume button or a D-pad arrow to repeat it
- Move around with the D-pad or use the touchpad to drive the TV cursor
- Open the TV's quick settings
- Switch between Live TV and HDMI inputs
- Launch the apps installed on the TV
- Type text into the TV from your keyboard
- Press number and color keys
- Turn the TV off, and on again with Wake-on-LAN

## Requirements

- An LG TV with webOS 3.0 or newer, on the same network as your computer or phone
- On phones, Android 12 or newer and a 64-bit ARM processor
- To turn the TV on: *Mobile TV On* or *Turn on via Wi-Fi*, under
  General → Devices → TV Management on the TV

## Install on Android

Mando has no stable release yet. To install the nightly build and keep it up to
date, add this repository to the F-Droid app:

    https://cleomenezesjr.github.io/mando/fdroid/repo?fingerprint=DB90C0CAF0C89EE5ECD7D79F26E76772B9CE5D10C0DF2820109E2BAB2EF1E55E

F-Droid uses the fingerprint to check that the repository is the real one.

Nightly builds have a higher version code than releases, so uninstall Mando
before you switch from nightly to a release.

## Build for Linux

You need `org.gnome.Sdk//51` and the `org.flatpak.Builder` app.

```sh
flatpak run --command=flatpak-builder org.flatpak.Builder \
    --user --install --force-clean build io.github.cleomenezesjr.Mando.yml
flatpak run io.github.cleomenezesjr.Mando
```

To build without Flatpak:

```sh
meson setup build --prefix=/usr
meson compile -C build
sudo meson install -C build
```

## Build for Android

[pixiewood](https://github.com/sp1ritCS/gtk-android-builder) builds GTK and the
other libraries for Android. The setup follows
[Tuba](https://github.com/GeopJr/Tuba). You need pixiewood, the Android SDK and
meson 1.9 or newer:

```sh
make android android_sdk="$ANDROID_HOME" release=1
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for signing, nightly builds and releases.

## Troubleshooting

- **The TV shows no pairing prompt**: check the IP address and turn on
  *LG Connect Apps* on the TV.
- **Mando connects, then drops**: close other remote apps, such as the one on
  your phone. If it still drops, choose *Forget Pairing* and pair again.
- **The TV does not turn on**: turn on *Mobile TV On* on the TV. Try an Ethernet
  cable if Wi-Fi fails.
- **D-pad buttons do nothing**: press one again. Mando reopens the connection
  when the TV has closed it.

## License

GPL-3.0-or-later. LG Electronics does not make or endorse Mando.
