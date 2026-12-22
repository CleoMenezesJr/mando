#if ANDROID
[CCode (cname = "g_io_openssl_load")]
extern void g_io_openssl_load (GLib.IOModule? module);
#endif

public class App : Adw.Application {
    public App () {
        Object (application_id: Config.APP_ID, flags: GLib.ApplicationFlags.DEFAULT_FLAGS);
    }

    construct {
        GLib.Intl.setlocale (GLib.LocaleCategory.ALL, "");
    }

    protected override void startup () {
        base.startup ();

        #if ANDROID
        // TLS is linked in statically, so GIO cannot find it as a module.
        g_io_openssl_load (null);
        #endif

        var quit_action = new GLib.SimpleAction ("quit", null);
        quit_action.activate.connect (() => quit ());
        add_action (quit_action);
        set_accels_for_action ("app.quit", {"<Primary>q"});
        set_accels_for_action ("win.settings", {"<Primary>comma"});

        var about_action = new GLib.SimpleAction ("about", null);
        about_action.activate.connect (show_about);
        add_action (about_action);
    }

    protected override void activate () {
        var win = active_window as AppWindow;
        if (win == null) {
            win = new AppWindow (this);
        }
        win.present ();
    }

    private void show_about () {
        var dialog = new Adw.AboutDialog ();
        dialog.application_name = "Mando";
        dialog.application_icon = Config.APP_ID;
        dialog.version = Config.VERSION;
        dialog.developer_name = "Cleo Menezes Jr.";
        dialog.developers = {"Cleo Menezes Jr."};
        dialog.copyright = "© 2026 Cleo Menezes Jr.";
        dialog.license_type = Gtk.License.GPL_3_0;
        dialog.website = "https://github.com/CleoMenezesJr/mando";
        dialog.issue_url = "https://github.com/CleoMenezesJr/mando/issues";
        dialog.present (active_window);
    }
}
