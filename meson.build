project (
    'Mando',
    ['c', 'vala'],
    version: '0.1.0',
    license: 'GPL-3.0-or-later',
    meson_version: '>= 1.0.0',
    default_options: [
        'warning_level=1',
    ],
)

app_id = 'io.github.cleomenezesjr.Mando'
gnome = import ('gnome')
i18n = import ('i18n')
android = host_machine.system () == 'android'

# Vala passes callbacks with looser types than clang accepts.
if meson.get_compiler ('c').get_id () == 'clang'
    add_project_arguments ('-Wno-incompatible-function-pointer-types', language: 'c')
endif

if android
    # Dependencies built as subprojects do not tell valac which VAPI to load.
    add_project_arguments (
        [
            '--define=ANDROID',
            '--vapidir=' + meson.project_source_root () / 'build-aux' / 'android' / 'vapi',
            '--pkg=gtk4',
            '--pkg=libadwaita-1',
            '--pkg=libsoup-3.0',
            '--pkg=json-glib-1.0',
            '--pkg=libsecret-1',
        ],
        language: 'vala',
    )
    subproject ('glib-networking', default_options: ['default_library=static'])
endif

conf = configuration_data ()
conf.set ('APP_ID', app_id)
conf.set ('VERSION', meson.project_version ())
conf.set ('LOCALEDIR', get_option ('prefix') / get_option ('localedir'))
add_project_arguments ('-DGETTEXT_PACKAGE="@0@"'.format (app_id), language: 'c')
config_vapi = configure_file (
    input: 'src' / 'config.vapi.in',
    output: 'config.vala',
    configuration: conf,
)

subdir ('data')
subdir ('src')
subdir ('po')

gnome.post_install (
    glib_compile_schemas: true,
    gtk_update_icon_cache: not android,
    update_desktop_database: true,
)
