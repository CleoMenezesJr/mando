/**
 * TV setup dialog: automatic SSDP discovery with nearby TV list, plus a
 * collapsible manual section for the IP/MAC entry.
 *
 * Built in code instead of a GtkBuilder template because the Vala compiler's
 * template validation does not resolve template children nested inside an
 * Adw.Dialog with this vapi/toolchain combination.
 */
public class SetupDialog : Adw.Dialog {
    public signal void connect_requested (string host, string mac);

    private Adw.PreferencesGroup tvs_group;
    private Adw.ActionRow searching_row;
    private Adw.Spinner searching_spinner;
    private Adw.ButtonRow search_again_row;
    private Adw.ExpanderRow manual_row;
    private Adw.EntryRow host_row;
    private Adw.EntryRow mac_row;
    private Gtk.Label status_label;

    private GenericArray<Adw.ActionRow> tv_rows = new GenericArray<Adw.ActionRow> ();

    construct {
        title = "Set Up TV";
        content_width = 440;

        // Nearby TVs -------------------------------------------------------
        searching_spinner = new Adw.Spinner ();

        searching_row = new Adw.ActionRow ();
        searching_row.title = "Searching the network…";
        searching_row.add_suffix (searching_spinner);

        search_again_row = new Adw.ButtonRow ();
        search_again_row.title = "Search Again";
        search_again_row.start_icon_name = "view-refresh-symbolic";
        search_again_row.activated.connect (() => {
            find_tvs.begin ();
        });

        tvs_group = new Adw.PreferencesGroup ();
        tvs_group.title = "Nearby TVs";
        tvs_group.description = "Choose a TV to connect.";
        tvs_group.add (searching_row);
        tvs_group.add (search_again_row);

        // Manual setup -----------------------------------------------------
        host_row = new Adw.EntryRow ();
        host_row.title = "TV IP address";
        host_row.show_apply_button = true;
        host_row.apply.connect (on_apply);

        mac_row = new Adw.EntryRow ();
        mac_row.title = "TV MAC address (optional)";
        mac_row.show_apply_button = true;
        mac_row.apply.connect (on_apply);

        manual_row = new Adw.ExpanderRow ();
        manual_row.title = "Manual Setup";
        manual_row.subtitle = "Type the TV address and press Enter";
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

        // Discover TVs automatically; manual entry stays available.
        find_tvs.begin ();
    }

    public void set_status (string message, bool busy) {
        status_label.label = message;
    }

    public void prepare (string title, string host, string mac) {
        this.title = title;
        host_row.text = host;
        mac_row.text = mac;
        manual_row.expanded = host != "" || mac != "";
    }

    private void on_apply () {
        var host = host_row.text.strip ();
        if (host == "") {
            set_status ("Enter the TV IP address.", false);
            return;
        }
        var mac = mac_row.text.strip ();
        if (mac != "" && !Webos.Wol.is_mac (mac)) {
            set_status ("The MAC address needs 12 digits, like AA:BB:CC:DD:EE:FF.", false);
            return;
        }
        connect_requested (host, mac);
    }

    private async void find_tvs () {
        clear_tv_rows ();
        searching_row.visible = true;

        Webos.DiscoveredTv[] tvs = {};
        try {
            tvs = yield Webos.Discovery.search ();
        } catch (GLib.Error e) {
            searching_row.visible = false;
            set_status ("Search failed: %s".printf (e.message), false);
            return;
        }

        searching_row.visible = false;

        if (tvs.length == 0) {
            set_status (
                "No TV found. Make sure the TV is on and on the same network, " +
                "or add it in Manual Setup below.",
                false
            );
            return;
        }

        set_status ("Found %u TV(s). Tap one to connect.".printf (tvs.length), false);

        foreach (var tv in tvs) {
            var row = new Adw.ActionRow ();
            // Adw.ActionRow is not activatable by default: without this it
            // has no hover feedback and the activated signal never fires.
            row.activatable = true;
            row.title = tv.host;
            row.subtitle = tv.location.replace ("http://", "").replace ("https://", "");
            row.add_prefix (new Gtk.Image.from_icon_name ("video-display-symbolic"));

            string found_host = tv.host;
            string found_location = tv.location;
            row.activated.connect (() => {
                GLib.debug ("mando: TV row activated: %s\n", found_host);
                connect_requested (found_host, "");
            });

            // Move the Search Again row to the end after adding this TV.
            tvs_group.remove (search_again_row);
            tvs_group.add (row);
            tv_rows.add (row);
            tvs_group.add (search_again_row);

            // Show the TV's friendly name as the title once fetched.
            Webos.Discovery.fetch_tv_name.begin (found_location, (obj, res) => {
                var name = Webos.Discovery.fetch_tv_name.end (res);
                if (name != null && row.get_parent () != null) {
                    row.title = name;
                }
            });
        }
    }

    private void clear_tv_rows () {
        foreach (var row in tv_rows) {
            tvs_group.remove (row);
        }
        tv_rows = new GenericArray<Adw.ActionRow> ();
    }
}
