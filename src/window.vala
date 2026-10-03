[GtkTemplate (ui = "/io/github/cleomenezesjr/WebOSRemote/window.ui")]
public class AppWindow : Adw.ApplicationWindow {
    [GtkChild] private unowned Adw.ViewSwitcher top_switcher;
    [GtkChild] private unowned Gtk.Revealer bottom_switcher_revealer;
    [GtkChild] private unowned Adw.ButtonContent status_content;
    [GtkChild] private unowned Gtk.Button status_button;
    [GtkChild] private unowned Gtk.Button power_button;
    [GtkChild] private unowned Adw.ToastOverlay toast_overlay;
    [GtkChild] private unowned Gtk.Box main_box;
    [GtkChild] private unowned Adw.StatusPage status_page;
    [GtkChild] private unowned Gtk.Button status_page_button;
    [GtkChild] private unowned Adw.Spinner status_spinner;
    [GtkChild] private unowned Gtk.Label now_playing_label;
    [GtkChild] private unowned Gtk.Button mute_button;
    [GtkChild] private unowned Gtk.Scale volume_scale;
    [GtkChild] private unowned Gtk.Button channel_up_button;
    [GtkChild] private unowned Gtk.Button channel_down_button;
    [GtkChild] private unowned Gtk.Button dpad_up_button;
    [GtkChild] private unowned Gtk.Button dpad_down_button;
    [GtkChild] private unowned Gtk.Button dpad_left_button;
    [GtkChild] private unowned Gtk.Button dpad_right_button;
    [GtkChild] private unowned Gtk.Button dpad_ok_button;
    [GtkChild] private unowned Gtk.Button back_button;
    [GtkChild] private unowned Gtk.Button home_button;
    [GtkChild] private unowned Gtk.Button rewind_button;
    [GtkChild] private unowned Gtk.Button play_button;
    [GtkChild] private unowned Gtk.Button pause_button;
    [GtkChild] private unowned Gtk.Button stop_button;
    [GtkChild] private unowned Gtk.Button forward_button;
    [GtkChild] private unowned Gtk.Entry text_entry;
    [GtkChild] private unowned Gtk.Button text_send_button;
    [GtkChild] private unowned Gtk.Button text_enter_button;
    [GtkChild] private unowned Gtk.Button text_backspace_button;
    [GtkChild] private unowned Gtk.Stack apps_stack;
    [GtkChild] private unowned Adw.Spinner apps_spinner;
    [GtkChild] private unowned Gtk.FlowBox app_flowbox;

    private enum UiState {
        DISCONNECTED,
        CONNECTING,
        PAIRING,
        CONNECTED,
    }

    private GLib.Settings app_settings;
    private Webos.Connection connection;
    private Webos.Pointer? pointer = null;
    private SetupDialog? setup_dialog = null;

    private UiState ui_state = UiState.DISCONNECTED;
    private bool updating_volume = false;
    private uint volume_send_id = 0;
    private bool expect_disconnect = false;
    private bool muted = false;

    private HashTable<string, string> app_titles;
    private string current_app = "";
    private string current_channel = "";

    public AppWindow (Gtk.Application app) {
        Object (application: app);
    }

    construct {
        app_settings = new GLib.Settings (Config.APP_ID);
        connection = new Webos.Connection ();
        app_titles = new HashTable<string, string> (GLib.str_hash, GLib.str_equal);

        // Adaptive view switching, per the HIG: a wide switcher in the
        // header on large windows, a narrow one at the bottom on small ones.
        var breakpoint = new Adw.Breakpoint (Adw.BreakpointCondition.parse ("max-width: 450sp"));
        breakpoint.add_setter (top_switcher, "visible", false);
        breakpoint.add_setter (bottom_switcher_revealer, "reveal-child", true);
        add_breakpoint (breakpoint);

        wire_connection ();
        wire_buttons ();
        wire_actions ();
        wire_keybindings ();

        update_ui_state (UiState.DISCONNECTED, "");

        var host = app_settings.get_string ("tv-host");
        if (host != "") {
            connect_to_tv (host, app_settings.get_string ("tv-mac"));
        } else {
            GLib.Timeout.add (200, () => {
                open_setup ();
                return Source.REMOVE;
            });
        }
    }

    // ------------------------------------------------------------------
    // Wiring
    // ------------------------------------------------------------------

    private void wire_connection () {
        connection.registered.connect (() => {
            print ("webos: registered (paired)\n");
            on_registered ();
        });

        connection.pairing_required.connect (() => {
            print ("webos: pairing required (confirm on TV)\n");
            update_ui_state (UiState.PAIRING, "Confirm the pairing request on your TV screen.");
            setup_dialog?.set_status ("Confirm the pairing request on your TV screen.", true);
            show_toast ("Confirm pairing on your TV");
        });

        connection.disconnected.connect ((reason) => {
            print ("webos: disconnected: %s\n", reason);
            pointer = null;
            if (expect_disconnect) {
                expect_disconnect = false;
                update_ui_state (UiState.DISCONNECTED, "The TV is off. Press the power button to wake it.");
            } else {
                update_ui_state (UiState.DISCONNECTED, "Disconnected: %s".printf (reason));
            }
            setup_dialog?.set_status ("Disconnected: %s".printf (reason), false);
        });

        connection.push.connect (on_push);
    }

    private void wire_buttons () {
        status_button.clicked.connect (open_setup);
        status_page_button.clicked.connect (open_setup);

        power_button.clicked.connect (on_power_clicked);

        volume_scale.value_changed.connect (() => {
            if (updating_volume) {
                return;
            }
            // Coalesce slider changes into one request.
            if (volume_send_id != 0) {
                Source.remove (volume_send_id);
            }
            volume_send_id = GLib.Timeout.add (150, () => {
                volume_send_id = 0;
                var payload = new Json.Object ();
                payload.set_int_member ("volume", (int) Math.round (volume_scale.get_value ()));
                connection.send_forget (Webos.Commands.SET_VOLUME, payload);
                return Source.REMOVE;
            });
        });

        mute_button.clicked.connect (() => {
            var payload = new Json.Object ();
            payload.set_boolean_member ("mute", !muted);
            connection.send_forget (Webos.Commands.SET_MUTE, payload);
        });

        channel_up_button.clicked.connect (() => connection.send_forget (Webos.Commands.CHANNEL_UP));
        channel_down_button.clicked.connect (() => connection.send_forget (Webos.Commands.CHANNEL_DOWN));

        dpad_up_button.clicked.connect (() => send_pointer_button ("KEY_UP"));
        dpad_down_button.clicked.connect (() => send_pointer_button ("KEY_DOWN"));
        dpad_left_button.clicked.connect (() => send_pointer_button ("KEY_LEFT"));
        dpad_right_button.clicked.connect (() => send_pointer_button ("KEY_RIGHT"));
        dpad_ok_button.clicked.connect (() => send_pointer_button ("KEY_ENTER"));
        back_button.clicked.connect (() => send_pointer_button ("KEY_BACK"));
        home_button.clicked.connect (() => send_pointer_button ("KEY_HOME"));

        rewind_button.clicked.connect (() => connection.send_forget (Webos.Commands.MEDIA_REWIND));
        play_button.clicked.connect (() => connection.send_forget (Webos.Commands.MEDIA_PLAY));
        pause_button.clicked.connect (() => connection.send_forget (Webos.Commands.MEDIA_PAUSE));
        stop_button.clicked.connect (() => connection.send_forget (Webos.Commands.MEDIA_STOP));
        forward_button.clicked.connect (() => connection.send_forget (Webos.Commands.MEDIA_FAST_FORWARD));

        text_send_button.clicked.connect (send_text_from_entry);
        text_entry.activate.connect (send_text_from_entry);
        text_enter_button.clicked.connect (() => {
            connection.send_forget (Webos.Commands.SEND_ENTER, new Json.Object ());
        });
        text_backspace_button.clicked.connect (() => {
            var payload = new Json.Object ();
            payload.set_int_member ("count", 1);
            connection.send_forget (Webos.Commands.DELETE_CHARS, payload);
        });

        app_flowbox.child_activated.connect ((child) => {
            var info = child.get_child ().get_data<Webos.AppInfo> ("app-info");
            if (info != null) {
                launch_app (info.id);
            }
        });
    }

    private void wire_actions () {
        var reconnect_action = new GLib.SimpleAction ("reconnect", null);
        reconnect_action.activate.connect (() => {
            var host = app_settings.get_string ("tv-host");
            if (host != "") {
                connection.disconnect_ws ();
                connect_to_tv (host);
            }
        });
        add_action (reconnect_action);

        var forget_action = new GLib.SimpleAction ("forget", null);
        forget_action.activate.connect (() => {
            expect_disconnect = true;
            var host = connection.host;
            Webos.Keyring.clear.begin (host, (obj, res) => {
                try {
                    Webos.Keyring.clear.end (res);
                } catch (GLib.Error e) {
                    warning ("Could not clear keyring entry: %s", e.message);
                }
            });
            connection.disconnect_ws ();
            update_ui_state (UiState.DISCONNECTED, "Pairing removed. Set up your TV again.");
            show_toast ("Pairing removed");
        });
        add_action (forget_action);
    }

    private void wire_keybindings () {
        // Desktop keyboard navigation, disabled while typing.
        var controller = new Gtk.ShortcutController ();
        add_controller (controller);
        add_keybinding (controller, "Up", dpad_up_button);
        add_keybinding (controller, "Down", dpad_down_button);
        add_keybinding (controller, "Left", dpad_left_button);
        add_keybinding (controller, "Right", dpad_right_button);
        add_keybinding (controller, "Return", dpad_ok_button);
        add_keybinding (controller, "KP_Enter", dpad_ok_button);
        add_keybinding (controller, "BackSpace", back_button);
        add_keybinding (controller, "h", home_button);
    }

    private void add_keybinding (Gtk.ShortcutController controller, string accelerator, Gtk.Button button) {
        var shortcut = new Gtk.Shortcut (
            Gtk.ShortcutTrigger.parse_string (accelerator),
            new Gtk.CallbackAction ((widget, args) => {
                var focus = focus_widget;
                if (focus is Gtk.Editable || focus is Gtk.TextView) {
                    return false;
                }
                button.activate ();
                return true;
            })
        );
        controller.add_shortcut (shortcut);
    }

    // ------------------------------------------------------------------
    // Connection lifecycle
    // ------------------------------------------------------------------

    public void connect_to_tv (string host, string mac = "") {
        if (ui_state == UiState.CONNECTING || ui_state == UiState.PAIRING) {
            return;
        }

        expect_disconnect = false;
        current_app = "";
        current_channel = "";
        update_now_playing ();

        var effective_mac = mac;
        if (effective_mac == "") {
            var found = Webos.Wol.lookup_mac (host);
            if (found != null) {
                effective_mac = found;
            }
        }
        app_settings.set_string ("tv-host", host);
        app_settings.set_string ("tv-mac", effective_mac);

        update_ui_state (UiState.CONNECTING, "Connecting to %s…".printf (host));
        setup_dialog?.set_status ("Connecting to %s…".printf (host), true);
        print ("webos: connecting to %s\n", host);

        connection.open.begin (host, (obj, res) => {
            try {
                connection.open.end (res);
                print ("webos: websocket open, register sent\n");
            } catch (GLib.Error e) {
                print ("webos: connect failed: %s\n", e.message);
                update_ui_state (UiState.DISCONNECTED, "Could not reach %s: %s".printf (host, e.message));
                setup_dialog?.set_status ("Could not reach %s: %s".printf (host, e.message), false);
            }
        });
    }

    private void on_registered () {
        update_ui_state (UiState.CONNECTED, "");
        setup_dialog?.close ();

        connection.subscribe (Webos.Commands.GET_VOLUME);
        connection.subscribe (Webos.Commands.CURRENT_CHANNEL);
        connection.subscribe (Webos.Commands.FOREGROUND_APP);

        load_apps ();
        request_pointer ();
    }

    private void on_push (string uri, Json.Object payload) {
        if (uri == Webos.Commands.GET_VOLUME) {
            var volume = payload.get_double_member_with_default ("volume", -1);
            if (volume >= 0) {
                updating_volume = true;
                volume_scale.set_value (volume);
                updating_volume = false;
            }
            muted = payload.get_boolean_member_with_default ("muted", muted);
            update_mute_icon ();
        } else if (uri == Webos.Commands.CURRENT_CHANNEL) {
            var number = payload.get_string_member_with_default ("channelNumber", "");
            if (number == "") {
                var numeric = payload.get_int_member_with_default ("channelNumber", 0);
                if (numeric > 0) {
                    number = numeric.to_string ();
                }
            }
            var name = payload.get_string_member_with_default ("channelName", "");
            if (number != "") {
                current_channel = "CH " + number + (name != "" ? " · " + name : "");
            } else {
                current_channel = "";
            }
            update_now_playing ();
        } else if (uri == Webos.Commands.FOREGROUND_APP) {
            var app_id = payload.get_string_member_with_default ("appId", "");
            if (app_id == "") {
                current_app = "";
            } else {
                current_app = app_titles.get (app_id) ?? app_id;
            }
            update_now_playing ();
        }
    }

    // ------------------------------------------------------------------
    // Remote controls
    // ------------------------------------------------------------------

    private void send_pointer_button (string key) {
        if (pointer != null && pointer.is_ready) {
            pointer.button (key);
        } else {
            show_toast ("The TV cursor is not ready yet");
        }
    }

    private void send_text_from_entry () {
        var text = text_entry.get_text ();
        if (text == "") {
            return;
        }
        var payload = new Json.Object ();
        payload.set_string_member ("text", text);
        connection.send_forget (Webos.Commands.SEND_TEXT, payload);
        text_entry.set_text ("");
    }

    private void launch_app (string id) {
        var payload = new Json.Object ();
        payload.set_string_member ("id", id);
        connection.send_forget (Webos.Commands.LAUNCH_APP, payload);
    }

    private void on_power_clicked () {
        if (ui_state == UiState.CONNECTED) {
            var dialog = new Adw.AlertDialog ("Turn off the TV?", "The TV will switch off.");
            dialog.add_response ("cancel", "Cancel");
            dialog.add_response ("off", "Turn off");
            dialog.set_response_appearance ("off", Adw.ResponseAppearance.DESTRUCTIVE);
            dialog.choose.begin (this, null, (obj, res) => {
                try {
                    if (dialog.choose.end (res) == "off") {
                        expect_disconnect = true;
                        connection.send_forget (Webos.Commands.POWER_OFF, new Json.Object ());
                    }
                } catch (GLib.Error e) {
                    // Dialog dismissed.
                }
            });
        } else if (ui_state == UiState.DISCONNECTED) {
            wake_tv ();
        }
    }

    private void wake_tv () {
        var mac = app_settings.get_string ("tv-mac");
        if (mac == "") {
            show_toast ("Add your TV's MAC address in setup to wake it over Wi-Fi");
            open_setup ();
            return;
        }

        Webos.Wol.send (mac, connection.host != "" ? connection.host : app_settings.get_string ("tv-host"));
        update_ui_state (UiState.DISCONNECTED, "Wake-on-LAN packet sent. Waiting for the TV…");
        show_toast ("Wake-on-LAN packet sent");

        GLib.Timeout.add_seconds (12, () => {
            if (ui_state == UiState.DISCONNECTED) {
                connect_to_tv (app_settings.get_string ("tv-host"));
            }
            return Source.REMOVE;
        });
    }

    // ------------------------------------------------------------------
    // Apps grid
    // ------------------------------------------------------------------

    private void load_apps () {
        apps_stack.visible_child_name = "spinner";

        connection.send.begin (Webos.Commands.LIST_APPS, null, (obj, res) => {
            try {
                var payload = connection.send.end (res);
                var launch_points = payload.get_array_member ("launchPoints");
                var model = new GLib.ListStore (typeof (Webos.AppInfo));

                for (uint i = 0; i < launch_points.get_length (); i++) {
                    var item = launch_points.get_object_element (i);
                    var id = item.get_string_member_with_default ("id", "");
                    if (id == "") {
                        continue;
                    }
                    var title = item.get_string_member_with_default ("title", id);
                    var icon = item.get_string_member_with_default ("icon", "");
                    app_titles[id] = title;
                    model.append (new Webos.AppInfo (id, title, icon));
                }

                app_flowbox.bind_model (model, make_app_tile);
                apps_stack.visible_child_name = model.n_items > 0 ? "apps" : "empty";
            } catch (GLib.Error e) {
                apps_stack.visible_child_name = "empty";
            }
        });
    }

    private Gtk.Widget make_app_tile (GLib.Object item) {
        var info = (Webos.AppInfo) item;

        var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 8);
        box.margin_top = 12;
        box.margin_bottom = 12;
        box.margin_start = 6;
        box.margin_end = 6;
        box.halign = Gtk.Align.CENTER;

        var image = new Gtk.Image ();
        image.pixel_size = 64;
        image.icon_name = "application-x-executable-symbolic";

        var label = new Gtk.Label (info.title);
        label.ellipsize = Pango.EllipsizeMode.END;
        label.max_width_chars = 12;
        label.justify = Gtk.Justification.CENTER;

        box.append (image);
        box.append (label);

        var child = new Gtk.FlowBoxChild ();
        child.child = box;
        child.set_data<Webos.AppInfo> ("app-info", info);

        if (info.icon_url != "") {
            info.load_icon.begin ((paintable) => {
                if (paintable != null) {
                    image.paintable = (Gdk.Paintable) paintable;
                }
            });
        }

        return child;
    }

    // ------------------------------------------------------------------
    // Pointer socket
    // ------------------------------------------------------------------

    private void request_pointer () {
        pointer = null;
        connection.send.begin (Webos.Commands.POINTER_SOCKET, null, (obj, res) => {
            try {
                var payload = connection.send.end (res);
                var path = payload.get_string_member_with_default ("socketPath", "");
                if (path == "") {
                    return;
                }
                var new_pointer = new Webos.Pointer ();
                new_pointer.open.begin (path, (o2, r2) => {
                    try {
                        new_pointer.open.end (r2);
                        pointer = new_pointer;
                    } catch (GLib.Error e) {
                        // Cursor navigation stays unavailable.
                    }
                });
            } catch (GLib.Error e) {
                // Cursor navigation stays unavailable.
            }
        });
    }

    // ------------------------------------------------------------------
    // Setup dialog
    // ------------------------------------------------------------------

    private void open_setup () {
        if (setup_dialog == null) {
            setup_dialog = new SetupDialog ();
            setup_dialog.connect_requested.connect ((host, mac) => {
                // Close the dialog so the window shows the connection state.
                setup_dialog.close ();
                connect_to_tv (host, mac);
            });
        }
        setup_dialog.set_status ("Enter the TV address or search the network.", false);
        setup_dialog.present (this);
    }

    // ------------------------------------------------------------------
    // UI state
    // ------------------------------------------------------------------

    private void update_ui_state (UiState state, string message) {
        ui_state = state;

        switch (state) {
            case UiState.CONNECTED:
                status_page.visible = false;
                main_box.visible = true;
                status_content.icon_name = "network-wireless-symbolic";
                status_content.label = connection.host != "" ? connection.host : "Connected";
                power_button.tooltip_text = "Power off";
                break;

            case UiState.CONNECTING:
                status_page.visible = true;
                main_box.visible = false;
                status_page.icon_name = "network-wireless-symbolic";
                status_page.title = "Connecting";
                status_page.description = message;
                status_page_button.sensitive = false;
                status_spinner.visible = true;
                status_content.icon_name = "network-wireless-offline-symbolic";
                status_content.label = "Connecting…";
                power_button.tooltip_text = "Power";
                break;

            case UiState.PAIRING:
                status_page.visible = true;
                main_box.visible = false;
                status_page.icon_name = "network-wireless-symbolic";
                status_page.title = "Pairing";
                status_page.description = message;
                status_page_button.sensitive = false;
                status_spinner.visible = true;
                status_content.icon_name = "network-wireless-offline-symbolic";
                status_content.label = "Pairing…";
                power_button.tooltip_text = "Power";
                break;

            case UiState.DISCONNECTED:
            default:
                status_page.visible = true;
                main_box.visible = false;
                status_page.icon_name = "network-wireless-offline-symbolic";
                status_page.title = "Not Connected";
                status_page.description = message != "" ? message : "Connect to an LG WebOS TV on your network.";
                status_page_button.sensitive = true;
                status_spinner.visible = false;
                status_content.icon_name = "network-wireless-offline-symbolic";
                status_content.label = "Not connected";
                power_button.tooltip_text = "Power on";
                break;
        }
    }

    private void update_mute_icon () {
        if (muted) {
            mute_button.icon_name = "audio-volume-muted-symbolic";
            mute_button.tooltip_text = "Unmute";
        } else {
            mute_button.icon_name = "audio-volume-high-symbolic";
            mute_button.tooltip_text = "Mute";
        }
    }

    private void update_now_playing () {
        if (current_channel != "" && current_app != "") {
            now_playing_label.label = current_channel + "  ·  " + current_app;
        } else if (current_channel != "") {
            now_playing_label.label = current_channel;
        } else if (current_app != "") {
            now_playing_label.label = current_app;
        } else {
            now_playing_label.label = "–";
        }
    }

    private void show_toast (string message) {
        var toast = new Adw.Toast (message);
        toast.timeout = 4;
        toast_overlay.add_toast (toast);
    }
}
