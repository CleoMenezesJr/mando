project (
    'WebOSRemote',
    ['c', 'vala'],
    version: '0.1.0',
    license: 'GPL-3.0-or-later',
    meson_version: '>= 1.0.0',
    default_options: [
        'warning_level=1',
    ],
)

app_id = 'io.github.cleomenezesjr.WebOSRemote'
gnome = import ('gnome')

conf = configuration_data ()
conf.set ('APP_ID', app_id)
conf.set ('VERSION', meson.project_version ())
config_vapi = configure_file (
    input: 'src' / 'config.vapi.in',
    output: 'config.vala',
    configuration: conf,
)

subdir ('data')
subdir ('src')

gnome.post_install (
    glib_compile_schemas: true,
    gtk_update_icon_cache: true,
    update_desktop_database: true,
)
