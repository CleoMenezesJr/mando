app_resources = gnome.compile_resources (
    'app-resources',
    'resources.xml',
)

sources = files (
    'main.vala',
    'application.vala',
    'window.vala',
    'setup-dialog.vala',
    'keypad-dialog.vala',
    'color-dots.vala',
    'webos/connection.vala',
    'webos/commands.vala',
    'webos/pointer.vala',
    'webos/discovery.vala',
    'webos/wol.vala',
    'webos/app-info.vala',
)

deps = [
    dependency ('gtk4'),
    dependency ('libadwaita-1', version: '>= 1.7'),
    dependency ('libsoup-3.0'),
    dependency ('json-glib-1.0'),
    dependency ('libsecret-1'),
]

# Required for the experimental GTK on Android builds (pixiewood).
# The kwarg only exists on meson >= 1.9, so it is applied conditionally.
exe_kwargs = {}
if android
    deps += dependency ('gioopenssl')
    sources += files ('android-bars.c')
endif
if meson.version ().version_compare ('>= 1.9')
    exe_kwargs += {'android_exe_type': 'application'}
endif

executable (
    app_id,
    sources,
    config_vapi,
    app_resources,
    dependencies: deps,
    vala_args: [
        '--target-glib=2.76',
    ],
    link_args: [
        '-lm',
    ],
    install: true,
    kwargs: exe_kwargs,
)

if not android
    test (
        'protocol',
        executable (
            'protocol-test',
            'protocol-test.vala',
            'webos/commands.vala',
            'webos/discovery.vala',
            dependencies: [dependency ('gio-2.0'), dependency ('libsoup-3.0')],
            build_by_default: false,
        ),
    )
endif
