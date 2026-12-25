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
    'webos/tv-socket.vala',
    'webos/discovery.vala',
    'webos/wol.vala',
    'webos/app-info.vala',
)
sources += gnome.compile_resources ('app-resources', 'resources.xml')

deps = [
    dependency ('gtk4'),
    dependency ('libadwaita-1', version: '>= 1.7'),
    dependency ('libsoup-3.0'),
    dependency ('json-glib-1.0'),
    dependency ('libsecret-1'),
]

exe_kwargs = {}
if android
    deps += dependency ('gioopenssl')
    sources += files ('android-bars.c')
    sources += gnome.compile_resources ('android-resources', 'android-resources.xml')
    exe_kwargs += {'android_exe_type': 'application'}
endif

executable (
    app_id,
    sources,
    config_vapi,
    dependencies: deps,
    vala_args: [
        '--target-glib=2.76',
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
            'webos/wol.vala',
            dependencies: [dependency ('gio-2.0'), dependency ('libsoup-3.0')],
            build_by_default: false,
        ),
    )
    test (
        'tv-socket',
        executable (
            'tv-socket-test',
            'tv-socket-test.vala',
            'webos/tv-socket.vala',
            dependencies: [dependency ('gio-2.0'), dependency ('libsoup-3.0')],
            build_by_default: false,
        ),
    )
endif
