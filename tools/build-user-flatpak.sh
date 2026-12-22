#!/bin/sh
# Build the Flatpak without flatpak-builder, entirely from the *user*
# installation of the SDK/Platform (no root needed).
#
# org.flatpak.Builder resolves runtimes against the system installation, so
# when org.gnome.Sdk is only installed for the user this manual pipeline
# (flatpak build-init / build / build-finish / build-export) gets the job done.
# The manifest file remains the source of truth for CI/Flathub.
set -eu
cd "$(dirname "$0")/.."

APP=io.github.cleomenezesjr.Mando
BUILD_DIR=.flatpak-user-build
REPO_DIR="$(pwd)/.flatpak-user-repo"

# 1. Sandbox from the user-installed SDK (no root needed)
if [ ! -f "$BUILD_DIR/metadata" ]; then
    rm -rf "$BUILD_DIR"
    flatpak build-init "$BUILD_DIR" "$APP" org.gnome.Sdk//51 org.gnome.Platform//51
fi

# 2. Configure, compile and install into the sandbox
if [ ! -f "$BUILD_DIR/_build/build.ninja" ]; then
    rm -rf "$BUILD_DIR/_build"
    flatpak build --filesystem="$(pwd)" "$BUILD_DIR" \
        meson setup --prefix=/app "$BUILD_DIR/_build"
fi
flatpak build --filesystem="$(pwd)" "$BUILD_DIR" \
    meson compile -C "$BUILD_DIR/_build"
flatpak build --filesystem="$(pwd)" "$BUILD_DIR" \
    meson install -C "$BUILD_DIR/_build"

# 3. Permissions (mirror of the manifest's finish-args)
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

# 4. Export into a local repo and install for the user
flatpak build-export "$REPO_DIR" "$BUILD_DIR"
flatpak --user remote-add --if-not-exists --no-gpg-verify localbuild "$REPO_DIR"
flatpak --user install --noninteractive --reinstall localbuild "$APP"

echo
echo "Installed. Run with: flatpak run $APP"
