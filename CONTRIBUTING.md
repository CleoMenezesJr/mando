# Contributing

## Code style

- 4 spaces, no tabs, no trailing whitespace, lines up to 120 columns.
- A space before every parenthesis in calls and declarations: `foo (bar)`.
- Braces on every `if`, `for` and `while`, opening on the same line.
- `PascalCase` for types, `snake_case` for methods and variables,
  `UPPER_CASE` for constants and enum values.
- `private` unless another file needs it.
- Use `async` for network and keyring access. Never block the main loop.
- Delete unused code. Do not comment it out.

## Comments

- Explain why: a protocol quirk, a workaround, a unit.
- If a comment repeats the code, delete it. If the code needs the comment to be
  understood, rename or simplify first.
- No section banners, no change history, no notes to the reader.

## Interface

- Follow the [GNOME HIG](https://developer.gnome.org/hig/).
- Prefer libadwaita widgets and style classes to custom CSS.
- Icon-only buttons need a tooltip.

## Translations

- Wrap text the user sees in `_ ()`, and set `translatable="yes"` in `window.ui`.
- Translate whole sentences. Do not join pieces with `+`.
- List new files with text in `po/POTFILES`.

To add a language, such as French:

```sh
meson setup build
meson compile -C build io.github.cleomenezesjr.Mando-pot
msginit -i po/io.github.cleomenezesjr.Mando.pot -o po/fr.po -l fr.UTF-8
echo fr >> po/LINGUAS
meson setup --reconfigure build
```

To refresh the translations after the text changes, run
`meson compile -C build io.github.cleomenezesjr.Mando-update-po`.

## TV protocol

- `ssap://`, `com.webos.*` and `urn:lge-com:*` names belong to LG. Never rename
  them. `src/protocol-test.vala` checks them.

## Before opening a pull request

```sh
meson setup build
meson compile -C build
meson test -C build
```

Put one change in each commit and write the subject as an order, such as
"Reject invalid MAC addresses".

## Android builds

GitHub Actions builds and signs an APK on each push to `main` and on each `v*`
tag. Everything lives in `build-aux/android`:

- `pixiewood.xml` pins the version of each library. To update one, change its
  `revision` and test the APK on a phone.
- `subprojects` holds the other libraries. Its `proxy-libintl` replacement loads
  the translations, because Android has no gettext.
- `icon` holds the launcher icons. Redraw them when the SVG icon changes.
- `nightly` holds the settings of the F-Droid repository.

The build needs two repository secrets:

- `ANDROID_KEYSTORE`: a PKCS12 file in base64, with a key named `mando`
- `ANDROID_KEYSTORE_KEY`: its password

Keep a copy of both. Android refuses updates signed with another key, so losing
them forces every user to uninstall the app first.

## Nightly builds

Each push to `main` replaces the APK in
`https://cleomenezesjr.github.io/mando/fdroid/repo`. The same key signs the APK
and the repository. The version code is the number of minutes since 1970, so
each nightly updates the one before.

GitHub Pages must use *GitHub Actions* as its source, under Settings → Pages.

## Releases

1. Add a `<release>` to `data/io.github.cleomenezesjr.Mando.metainfo.xml.in` and
   set the same version in `meson.build`.
2. Describe the changes in `fastlane/metadata/android/*/changelogs/<code>.txt`.
   The code is major × 1048576 + minor × 1024 + patch, so 0.1.0 is 1024.
3. Commit, then push a tag such as `v0.1.0`.
4. GitHub Actions drafts a release with the APK. Review it and publish it.
