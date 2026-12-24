private class TvRow : Adw.ActionRow {
    public signal void disconnect_clicked ();

    public string host;
    private string address = "";
    private Gtk.Button disconnect_button;

    public TvRow (string host) {
        this.host = host;
        use_markup = false;
        title = host;
        add_prefix (new Gtk.Image.from_icon_name ("video-display-symbolic"));

        disconnect_button = new Gtk.Button.with_label (_ ("Disconnect"));
        disconnect_button.valign = Gtk.Align.CENTER;
        disconnect_button.clicked.connect (() => disconnect_clicked ());
        add_suffix (disconnect_button);
    }

    public void set_connected (bool connected) {
        activatable = !connected;
        disconnect_button.visible = connected;
        subtitle = connected ? _ ("Connected") : address;
    }

    public void set_location (string location) {
        address = location.replace ("http://", "").replace ("https://", "");
        if (activatable) {
            subtitle = address;
        }
    }
}

public class SetupDialog : Adw.Dialog {
    public signal void connect_requested (string host, string mac, string name);
    public signal void disconnect_requested ();

    private Adw.PreferencesGroup tvs_group;
    private Adw.ActionRow searching_row;
    private Adw.Spinner searching_spinner;
    private Adw.ButtonRow search_again_row;
    private Adw.ExpanderRow manual_row;
    private Adw.EntryRow host_row;
    private Adw.EntryRow mac_row;
    private Gtk.Label status_label;
    private string connected_host = "";
    private string connected_name = "";
    private string saved_host = "";
    private string saved_name = "";

    private GenericArray<TvRow> tv_rows = new GenericArray<TvRow> ();

    construct {
        title = _ ("Set Up TV");
        content_width = 450;

        searching_spinner = new Adw.Spinner ();

        searching_row = new Adw.ActionRow ();
        searching_row.title = _ ("Searching the network…");
        searching_row.add_suffix (searching_spinner);

        search_again_row = new Adw.ButtonRow ();
        search_again_row.title = _ ("Search Again");
        search_again_row.start_icon_name = "view-refresh-symbolic";
        search_again_row.activated.connect (() => {
            find_tvs.begin ();
        });

        tvs_group = new Adw.PreferencesGroup ();
        tvs_group.title = _ ("Nearby TVs");
        tvs_group.description = _ ("Choose a TV to connect.");
        tvs_group.add (searching_row);
        tvs_group.add (search_again_row);

        host_row = new Adw.EntryRow ();
        host_row.title = _ ("TV IP address");
        host_row.show_apply_button = true;
        host_row.apply.connect (on_apply);

        mac_row = new Adw.EntryRow ();
        mac_row.title = _ ("TV MAC address (optional)");
        mac_row.show_apply_button = true;
        mac_row.apply.connect (on_apply);

        manual_row = new Adw.ExpanderRow ();
        manual_row.title = _ ("Manual Setup");
        manual_row.subtitle = _ ("Type the TV address and press Enter");
        manual_row.add_row (host_row);
        manual_row.add_row (mac_row);

        var manual_group = new Adw.PreferencesGroup ();
        manual_group.add (manual_row);

        status_label = new Gtk.Label ("");
        status_label.wrap = true;
        status_label.justify = Gtk.Justification.CENTER;
        status_label.add_css_class ("dimmed");

        var content_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);
        content_box.margin_top = 6;
        content_box.margin_bottom = 24;
        content_box.margin_start = 18;
        content_box.margin_end = 18;
        content_box.append (tvs_group);
        content_box.append (manual_group);
        content_box.append (status_label);

        var toolbar_view = new Adw.ToolbarView ();
        var header = new Adw.HeaderBar ();
        header.show_title = false;
        toolbar_view.add_top_bar (header);
        toolbar_view.content = content_box;

        child = toolbar_view;

        find_tvs.begin ();
    }

    public void set_connected_tv (string host, string name) {
        connected_host = host;
        connected_name = name;
        searching_row.title = connected_host != "" ? _ ("Searching for other TVs…") : _ ("Searching the network…");
        if (host != "") {
            ensure_row (host).title = name;
        }
        foreach (var row in tv_rows) {
            row.set_connected (row.host == host);
        }
    }

    public void set_status (string message) {
        status_label.label = message;
    }

    public void prepare (string title, string host, string mac, string name) {
        this.title = title;
        saved_host = host;
        saved_name = name;
        show_saved_tv ();
        host_row.text = host;
        mac_row.text = mac;
        manual_row.expanded = host != "" || mac != "";
    }

    // A TV that is off does not answer the search.
    private void show_saved_tv () {
        if (saved_host != "") {
            var row = ensure_row (saved_host);
            row.title = saved_name;
            row.set_location (saved_host);
        }
    }

    private void on_apply () {
        var host = host_row.text.strip ();
        if (host == "") {
            set_status (_ ("Enter the TV IP address."));
            return;
        }
        var mac = mac_row.text.strip ();
        if (mac != "" && !Webos.Wol.is_mac (mac)) {
            set_status (_ ("The MAC address needs 12 digits, like AA:BB:CC:DD:EE:FF."));
            return;
        }
        connect_requested (host, mac, "");
    }

    private async void find_tvs () {
        clear_tv_rows ();
        show_saved_tv ();
        if (connected_host != "") {
            ensure_row (connected_host).title = connected_name;
        }
        searching_row.visible = true;
        search_again_row.sensitive = false;

        Webos.DiscoveredTv[] tvs = {};
        try {
            tvs = yield Webos.Discovery.search ();
        } catch (GLib.Error e) {
            searching_row.visible = false;
            search_again_row.sensitive = true;
            set_status (_ ("Search failed: %s").printf (e.message));
            return;
        }

        searching_row.visible = false;
        search_again_row.sensitive = true;

        if (connected_host == "" && tvs.length == 0) {
            set_status (
                _ ("No TV found. Turn the TV on and connect it to this network, or add it in Manual Setup below.")
            );
            return;
        }

        set_status ("");

        foreach (var tv in tvs) {
            var row = ensure_row (tv.host);
            row.set_location (tv.location);
            Webos.Discovery.fetch_tv_name.begin (tv.location, (obj, res) => {
                var name = Webos.Discovery.fetch_tv_name.end (res);
                if (name != null && row.get_parent () != null) {
                    row.title = name;
                }
            });
        }
    }

    private TvRow ensure_row (string host) {
        foreach (var existing in tv_rows) {
            if (existing.host == host) {
                return existing;
            }
        }

        var row = new TvRow (host);
        row.set_connected (host == connected_host);
        row.disconnect_clicked.connect (() => disconnect_requested ());
        row.activated.connect (() => {
            GLib.debug ("mando: TV row activated: %s\n", host);
            connect_requested (host, "", row.title != host ? row.title : "");
        });

        tvs_group.remove (searching_row);
        tvs_group.remove (search_again_row);
        tvs_group.add (row);
        tvs_group.add (searching_row);
        tvs_group.add (search_again_row);
        tv_rows.add (row);
        return row;
    }

    private void clear_tv_rows () {
        foreach (var row in tv_rows) {
            tvs_group.remove (row);
        }
        tv_rows = new GenericArray<TvRow> ();
    }
}
