if android
    # pixiewood needs the metainfo namespace, but gettext finds no strings with it.
    configure_file (
        input: app_id + '.metainfo.xml.in',
        output: app_id + '.metainfo.xml',
        command: [
            'sed',
            's|<component |<component xmlns="https://specifications.freedesktop.org/metainfo/1.0" |',
            '@INPUT@',
        ],
        capture: true,
    )
else
    i18n.merge_file (
        input: app_id + '.metainfo.xml.in',
        output: app_id + '.metainfo.xml',
        po_dir: '..' / 'po',
        install: true,
        install_dir: get_option ('datadir') / 'metainfo',
    )
endif

i18n.merge_file (
    type: 'desktop',
    input: app_id + '.desktop.in',
    output: app_id + '.desktop',
    po_dir: '..' / 'po',
    install: true,
    install_dir: get_option ('datadir') / 'applications',
)

install_data (
    app_id + '.gschema.xml',
    install_dir: get_option ('datadir') / 'glib-2.0' / 'schemas',
    # pixiewood only packs files with this tag, and the app aborts without its schema.
    install_tag: 'runtime',
)

install_data (
    'icons' / 'hicolor' / 'scalable' / 'apps' / (app_id + '.svg'),
    install_dir: get_option ('datadir') / 'icons' / 'hicolor' / 'scalable' / 'apps',
)

install_data (
    'icons' / 'hicolor' / 'symbolic' / 'apps' / (app_id + '-symbolic.svg'),
    install_dir: get_option ('datadir') / 'icons' / 'hicolor' / 'symbolic' / 'apps',
)

install_data (
    '..' / 'NOTICE',
    install_dir: get_option ('datadir') / 'metainfo',
    rename: app_id + '.NOTICE'
)
install_data (
    '..' / 'LICENSE',
    install_dir: get_option ('datadir') / 'metainfo',
    rename: app_id + '.LICENSE'
)
