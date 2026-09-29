/**
 * TV setup dialog: IP entry, optional MAC and SSDP discovery.
 *
 * Built in code instead of a GtkBuilder template because the Vala compiler's
 * template validation does not resolve template children nested inside an
 * Adw.Dialog with this vapi/toolchain combination.
 */
public class SetupDialog : Adw.Dialog {
    public signal void connect_requested (string host, string mac);

    private Adw.EntryRow host_row;
    private Adw.EntryRow mac_row;
    private Gtk.Button connect_button;
    private Gtk.ListBox tv_list;
    private Gtk.Label status_label;
    private Gtk.Spinner spinner;

    construct {
        title = "Set Up TV";
        content_width = 440;

        host_row = new Adw.EntryRow ();
        host_row.title = "TV IP address";
        host_row.changed.connect (on_host_changed);

        mac_row = new Adw.EntryRow ();
        mac_row.title = "TV MAC address (optional)";
        mac_row.show_apply_button = false;

        var tv_group = new Adw.PreferencesGroup ();
        tv_group.title = "TV";
        tv_group.description = "Enter the TV address or search the network. " +
            "The first connection asks for confirmation on the TV.";
        tv_group.add (host_row);
        tv_group.add (mac_row);

        tv_list = new Gtk.ListBox ();
        tv_list.selection_mode = Gtk.SelectionMode.NONE;
        tv_list.activate_on_single_click = true;
        tv_list.add_css_class ("boxed-list");

        status_label = new Gtk.Label ("Searching the network for TVs…");
        status_label.wrap = true;
        status_label.justify = Gtk.Justification.CENTER;
        status_label.add_css_class ("dimmed");

        spinner = new Gtk.Spinner ();
        spinner.visible = false;
        spinner.width_request = 20;
        spinner.height_request = 20;

        connect_button = new Gtk.Button.with_label ("Connect");
        connect_button.sensitive = false;
        connect_button.add_css_class ("suggested-action");
        connect_button.add_css_class ("pill");
        connect_button.clicked.connect (on_connect_clicked);

        var connect_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
        connect_box.append (spinner);
        connect_box.append (connect_button);

        var find_button = new Gtk.Button ();
        var find_content = new Adw.ButtonContent ();
        find_content.icon_name = "radar-symbolic";
        find_content.label = "Find TVs";
        find_button.child = find_content;
        find_button.tooltip_text = "Search the network for TVs";
        find_button.clicked.connect (() => { find_tvs.begin (); });

        var actions_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
        actions_box.halign = Gtk.Align.CENTER;
        actions_box.append (find_button);
        actions_box.append (connect_box);

        var content_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);
        content_box.margin_top = 6;
        content_box.margin_bottom = 24;
        content_box.margin_start = 18;
        content_box.margin_end = 18;
        content_box.append (tv_group);
        content_box.append (tv_list);
        content_box.append (status_label);
        content_box.append (actions_box);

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
        spinner.visible = busy;
        spinner.spinning = busy;
    }

    private void on_host_changed () {
        connect_button.sensitive = host_row.text.strip () != "";

        // Auto-fill the MAC address for Wake-on-LAN from the ARP table.
        if (mac_row.text.strip () == "") {
            var mac = Webos.Wol.lookup_mac (host_row.text.strip ());
            if (mac != null) {
                mac_row.text = mac;
            }
        }
    }

    private void on_connect_clicked () {
        connect_requested (host_row.text.strip (), mac_row.text.strip ());
    }

    private async void find_tvs () {
        clear_list ();
        set_status ("Searching the network for TVs…", true);

        string[] hosts = {};
        try {
            hosts = yield Webos.Discovery.search ();
        } catch (GLib.Error e) {
            set_status ("Search failed: %s".printf (e.message), false);
            return;
        }

        if (hosts.length == 0) {
            set_status (
                "No TV found. Make sure the TV is on and on the same network, " +
                "or enter the IP address manually.",
                false
            );
            return;
        }

        foreach (var host in hosts) {
            var row = new Adw.ActionRow ();
            row.title = host;
            string found_host = host;
            row.activated.connect (() => {
                host_row.text = found_host;
            });
            tv_list.append (row);
        }

        set_status ("Found %u TV(s). Tap one to use it.".printf (hosts.length), false);
    }

    private void clear_list () {
        var child = tv_list.get_first_child ();
        while (child != null) {
            var next = child.get_next_sibling ();
            tv_list.remove (child);
            child = next;
        }
    }
}
