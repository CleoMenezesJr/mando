install_data (
    app_id + '.metainfo.xml',
    install_dir: get_option ('datadir') / 'metainfo',
)

desktop_file = configure_file (
    input: app_id + '.desktop.in',
    output: app_id + '.desktop',
    copy: true,
)
install_data (
    desktop_file,
    install_dir: get_option ('datadir') / 'applications',
)

install_data (
    app_id + '.gschema.xml',
    install_dir: get_option ('datadir') / 'glib-2.0' / 'schemas',
)
gnome.compile_schemas ()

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
