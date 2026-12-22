#!/bin/sh
# Builds and installs the Flatpak with an SDK from the user installation.
# org.flatpak.Builder only looks for the SDK in the system installation.
set -eu
cd "$(dirname "$0")/.."

APP=io.github.cleomenezesjr.Mando
BUILD_DIR=.flatpak-user-build
REPO_DIR="$(pwd)/.flatpak-user-repo"

if [ ! -f "$BUILD_DIR/metadata" ]; then
    rm -rf "$BUILD_DIR"
    flatpak build-init "$BUILD_DIR" "$APP" org.gnome.Sdk//51 org.gnome.Platform//51
fi

# --reconfigure makes meson notice languages added to po/LINGUAS.
flatpak build --filesystem="$(pwd)" "$BUILD_DIR" \
    meson setup --reconfigure --prefix=/app "$BUILD_DIR/_build"
flatpak build --filesystem="$(pwd)" "$BUILD_DIR" \
    meson compile -C "$BUILD_DIR/_build"
flatpak build --filesystem="$(pwd)" "$BUILD_DIR" \
    meson install -C "$BUILD_DIR/_build"

# Keep these permissions equal to finish-args in the manifest.
# build-finish copies the icon and desktop file into export/, but only when
# export/ does not exist yet.
rm -rf "$BUILD_DIR/export"
flatpak build-finish \
    --command="$APP" \
    --share=ipc \
    --share=network \
    --socket=fallback-x11 \
    --socket=wayland \
    --device=dri \
    --talk-name=org.freedesktop.secrets \
    "$BUILD_DIR"

flatpak build-export "$REPO_DIR" "$BUILD_DIR"
flatpak --user remote-add --if-not-exists --no-gpg-verify localbuild "$REPO_DIR"
flatpak --user install --noninteractive --reinstall localbuild "$APP"

echo
echo "Installed. Run with: flatpak run $APP"
