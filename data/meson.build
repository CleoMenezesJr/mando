metainfo = files (app_id + '.metainfo.xml.in')
if android
    # pixiewood needs this namespace, and reads the app's languages from the merged file.
    metainfo = configure_file (
        input: metainfo,
        output: app_id + '.metainfo.xml.in',
        command: [
            'sed',
            's|<component |<component xmlns="https://specifications.freedesktop.org/metainfo/1.0" |',
            '@INPUT@',
        ],
        capture: true,
    )
endif

i18n.merge_file (
    input: metainfo,
    output: app_id + '.metainfo.xml',
    po_dir: '..' / 'po',
    install: true,
    install_dir: get_option ('datadir') / 'metainfo',
)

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
    '..' / 'LICENSE',
    '..' / 'NOTICE',
    install_dir: get_option ('datadir') / 'licenses' / app_id,
)
