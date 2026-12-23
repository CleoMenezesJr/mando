public class App : Adw.Application {
    public App () {
        Object (application_id: Config.APP_ID, flags: GLib.ApplicationFlags.DEFAULT_FLAGS);
    }

    protected override void startup () {
        base.startup ();

        #if ANDROID
        follow_accent_color ();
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

    #if ANDROID
    // libadwaita rounds the system accent to one of its nine colors. Use the exact one.
    private void follow_accent_color () {
        var display = Gdk.Display.get_default ();
        var provider = new Gtk.CssProvider ();
        Gtk.StyleContext.add_provider_for_display (display, provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
        display.notify["accent-color"].connect (() => load_accent_color (display, provider));
        load_accent_color (display, provider);
    }

    // Android accents are too muted to show in the window tint, so raise their chroma to that of GNOME's.
    private const string ACCENT_CSS = """:root {
        --accent-bg-color: %s;
        --tint-color: oklch(from var(--accent-color) l min(calc(c * 2), 0.16) h);
    }""";

    private void load_accent_color (Gdk.Display display, Gtk.CssProvider provider) {
        Gdk.RGBA? color = null;
        display.get ("accent-color", out color);
        if (color != null) {
            provider.load_from_string (ACCENT_CSS.printf (color.to_string ()));
        }
    }
    #endif

    protected override void activate () {
        var win = active_window as AppWindow;
        if (win == null) {
            win = new AppWindow (this);
        }
        win.present ();
    }

    private void show_about () {
        var dialog = new Adw.AboutDialog ();
        dialog.content_width = 450;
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
