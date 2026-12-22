#if ANDROID
[CCode (cname = "g_io_openssl_load")]
extern void g_io_openssl_load (GLib.IOModule? module);

private void setup_android () {
    // TLS is linked in statically, so GIO cannot find it as a module.
    g_io_openssl_load (null);

    // Android has neither dconf nor a keyring service, so use files private to the app.
    Environment.set_variable ("GSETTINGS_BACKEND", "keyfile", true);
    Environment.set_variable ("SECRET_BACKEND", "file", true);
    Environment.set_variable ("SECRET_FILE_TEST_PASSWORD", Config.APP_ID, true);

    var files = "/data/data/%s/files".printf (Config.APP_ID.down ());
    Environment.set_variable ("FONTCONFIG_FILE", files + "/etc/fonts/fonts.conf", true);
}
#endif

int main (string[] args) {
    Intl.setlocale (LocaleCategory.ALL, "");
    Intl.bindtextdomain (Config.APP_ID, Config.LOCALEDIR);
    Intl.bind_textdomain_codeset (Config.APP_ID, "UTF-8");
    Intl.textdomain (Config.APP_ID);

    #if ANDROID
    setup_android ();
    #endif

    var app = new App ();
    return app.run (args);
}
