[GtkTemplate (ui = "/io/github/cleomenezesjr/WebOSRemote/setup-dialog.ui")]
public class SetupDialog : Adw.Dialog {
    public signal void connect_requested (string host, string mac);

    [GtkChild] private unowned Adw.EntryRow host_row;
    [GtkChild] private unowned Adw.EntryRow mac_row;
    [GtkChild] private unowned Gtk.Button connect_button;
    [GtkChild] private unowned Gtk.ListBox tv_list;
    [GtkChild] private unowned Gtk.Label status_label;
    [GtkChild] private unowned Gtk.Spinner spinner;

    construct {
        tv_list.set_activate_on_single_click (true);
    }

    public void set_status (string message, bool busy) {
        status_label.label = message;
        spinner.visible = busy;
        spinner.spinning = busy;
    }

    [GtkCallback]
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

    [GtkCallback]
    private void on_find_clicked () {
        find_tvs.begin ();
    }

    [GtkCallback]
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
