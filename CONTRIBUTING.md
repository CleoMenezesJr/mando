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

To add a language, such as Brazilian Portuguese:

```sh
meson setup build
meson compile -C build io.github.cleomenezesjr.Mando-pot
msginit -i po/io.github.cleomenezesjr.Mando.pot -o po/pt_BR.po -l pt_BR.UTF-8
echo pt_BR >> po/LINGUAS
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
