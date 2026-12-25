#if ANDROID
[CCode (cname = "mando_set_bars_color")]
extern void set_bars_color (Gdk.Surface surface, Gdk.RGBA color);
#endif

private class TvInput : GLib.Object {
    public string label;
    public string app_id;
    public string input_id;
    public bool connected;
    public bool is_live;

    public TvInput (string label, string app_id, string input_id, bool connected, bool is_live) {
        this.label = label;
        this.app_id = app_id;
        this.input_id = input_id;
        this.connected = connected;
        this.is_live = is_live;
    }
}

[GtkTemplate (ui = "/io/github/cleomenezesjr/Mando/window.ui")]
public class AppWindow : Adw.ApplicationWindow {
    [GtkChild] private unowned Adw.ViewSwitcher top_switcher;
    [GtkChild] private unowned Adw.ViewSwitcherBar bottom_switcher_bar;
    [GtkChild] private unowned Adw.ButtonContent status_content;
    [GtkChild] private unowned Gtk.Button status_button;
    [GtkChild] private unowned Gtk.Button power_button;
    [GtkChild] private unowned Gtk.MenuButton input_button;
    [GtkChild] private unowned Adw.ToastOverlay toast_overlay;
    [GtkChild] private unowned Gtk.Stack content_stack;
    [GtkChild] private unowned Gtk.Box main_box;
    [GtkChild] private unowned Adw.StatusPage status_page;
    [GtkChild] private unowned Gtk.Button status_page_button;
    [GtkChild] private unowned Gtk.Box status_busy_box;
    [GtkChild] private unowned Gtk.Label status_spinner_label;
    [GtkChild] private unowned Gtk.Button mute_button;
    [GtkChild] private unowned Gtk.Button volume_down_button;
    [GtkChild] private unowned Gtk.Button volume_up_button;
    [GtkChild] private unowned Adw.BreakpointBin remote_bin;
    [GtkChild] private unowned Gtk.Box remote_page;
    [GtkChild] private unowned Gtk.Stack mode_stack;
    [GtkChild] private unowned Gtk.Grid dpad_grid;
    [GtkChild] private unowned Gtk.DrawingArea touchpad_area;
    [GtkChild] private unowned Adw.ToggleGroup mode_toggle;
    [GtkChild] private unowned Gtk.Button channel_up_button;
    [GtkChild] private unowned Gtk.Button channel_down_button;
    [GtkChild] private unowned Gtk.Button dpad_up_button;
    [GtkChild] private unowned Gtk.Button dpad_down_button;
    [GtkChild] private unowned Gtk.Button dpad_left_button;
    [GtkChild] private unowned Gtk.Button dpad_right_button;
    [GtkChild] private unowned Gtk.Button dpad_ok_button;
    [GtkChild] private unowned Gtk.Button back_button;
    [GtkChild] private unowned Gtk.Button home_button;
    [GtkChild] private unowned Gtk.Button quick_settings_button;
    [GtkChild] private unowned Gtk.Button rewind_button;
    [GtkChild] private unowned Gtk.Button play_button;
    [GtkChild] private unowned Gtk.Button pause_button;
    [GtkChild] private unowned Gtk.Button stop_button;
    [GtkChild] private unowned Gtk.Button forward_button;
    [GtkChild] private unowned Gtk.Button red_button;
    [GtkChild] private unowned Gtk.Button green_button;
    [GtkChild] private unowned Gtk.Button yellow_button;
    [GtkChild] private unowned Gtk.Button blue_button;
    [GtkChild] private unowned Gtk.Button numbers_button;
    [GtkChild] private unowned Adw.EntryRow text_entry;
    [GtkChild] private unowned Adw.ButtonRow text_enter_row;
    [GtkChild] private unowned Adw.ButtonRow text_backspace_row;
    [GtkChild] private unowned Gtk.Stack apps_stack;
    [GtkChild] private unowned Gtk.FlowBox app_flowbox;
    [GtkChild] private unowned Gtk.Button apps_retry_button;

    private enum UiState {
        DISCONNECTED,
        CONNECTING,
        PAIRING,
        CONNECTED,
        TV_OFF,
    }

    private struct KeySize {
        public string condition;
        public string css_class;
    }

    private const uint WAKE_SECONDS = 45;
    private const uint REPEAT_MS = 150;
    private const string NARROW = "max-width: 450sp";
    private const KeySize[] KEY_SIZES = {
        { "min-width: 380sp and min-height: 738sp", "large-keys" },
        { "min-width: 410sp and min-height: 788sp", "larger-keys" },
    };

    private GLib.Settings app_settings;
    private Webos.Connection connection;
    private Webos.Pointer? pointer = null;
    private SetupDialog? setup_dialog = null;
    private KeypadDialog? keypad_dialog = null;

    private UiState ui_state = UiState.DISCONNECTED;
    private GLib.Cancellable attempt = new GLib.Cancellable ();
    private bool expect_disconnect = false;
    private bool waking = false;
    private bool apps_may_be_late = false;
    private bool muted = false;
    private int64 volume = -1;
    private Adw.Toast volume_toast = new Adw.Toast ("") { timeout = 2 };
    private bool touchpad_dragged = false;
    private uint repeat_id = 0;
    private int touchpad_last_x = 0;
    private int touchpad_last_y = 0;
    private double scroll_x = 0;
    private double scroll_y = 0;
    private Gtk.GestureZoom two_fingers;
    private double fingers_x = 0;
    private double fingers_y = 0;

    private HashTable<string, string> app_titles;
    private GenericArray<TvInput> inputs = new GenericArray<TvInput> ();
    private Gtk.Popover input_popover;
    private Gtk.ListBox input_listbox;
    private string current_app_id = "";

    public AppWindow (Gtk.Application app) {
        Object (application: app);
    }

    construct {
        app_settings = new GLib.Settings (Config.APP_ID);
        connection = new Webos.Connection ();
        app_titles = new HashTable<string, string> (GLib.str_hash, GLib.str_equal);

        input_listbox = new Gtk.ListBox ();
        input_listbox.selection_mode = Gtk.SelectionMode.NONE;
        input_listbox.width_request = 220;
        input_listbox.row_activated.connect (on_input_row_activated);

        input_popover = new Gtk.Popover ();
        input_popover.child = input_listbox;
        input_popover.map.connect (load_inputs);
        input_button.popover = input_popover;

        add_breakpoints ();

        #if ANDROID
        notify["is-active"].connect (paint_system_bars);
        Adw.StyleManager.get_default ().notify["dark"].connect (paint_system_bars);
        #endif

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
                open_setup (false);
                return Source.REMOVE;
            });
        }
    }

    private void add_breakpoints () {
        var narrow = new Adw.Breakpoint (Adw.BreakpointCondition.parse (NARROW));
        narrow.add_setter (top_switcher, "visible", false);
        narrow.add_setter (bottom_switcher_bar, "reveal", true);
        add_breakpoint (narrow);

        // A breakpoint change drops the focus inside its container. The on-screen keyboard changes
        // the window height and closes without focus, so keep height conditions off the window.
        foreach (var size in KEY_SIZES) {
            var css_class = size.css_class;
            var breakpoint = new Adw.Breakpoint (Adw.BreakpointCondition.parse (size.condition));
            breakpoint.apply.connect (() => remote_page.add_css_class (css_class));
            breakpoint.unapply.connect (() => remote_page.remove_css_class (css_class));
            remote_bin.add_breakpoint (breakpoint);
        }
    }

    #if ANDROID
    private void paint_system_bars () {
        // GTK repaints them on the same events, so go after it.
        GLib.Idle.add (() => {
            if (get_surface () != null) {
                set_bars_color (get_surface (), touchpad_area.get_color ());
            }
            return Source.REMOVE;
        });
    }
    #endif

    private void wire_connection () {
        connection.registered.connect (() => {
            GLib.debug ("mando: registered (paired)\n");
            on_registered ();
        });

        connection.pairing_required.connect (() => {
            GLib.debug ("mando: pairing required (confirm on TV)\n");
            update_ui_state (UiState.PAIRING, _ ("Accept the pairing request on the TV."));
            setup_dialog?.set_status (_ ("Accept the pairing request on the TV."));
        });

        connection.disconnected.connect ((reason) => {
            GLib.debug ("mando: disconnected: %s\n", reason);
            pointer = null;
            if (expect_disconnect || ui_state == UiState.TV_OFF) {
                expect_disconnect = false;
                update_ui_state (UiState.TV_OFF, "");
                return;
            } else if (waking && ui_state == UiState.CONNECTING) {
                connect_later (connection.host, 1, 0);
                return;
            } else if (ui_state == UiState.CONNECTED) {
                reconnect ();
                return;
            } else {
                update_ui_state (UiState.DISCONNECTED, _ ("Disconnected: %s").printf (reason));
            }
            setup_dialog?.set_status (_ ("Disconnected: %s").printf (reason));
        });

        connection.push.connect (on_push);
    }

    private void wire_buttons () {
        status_button.action_name = "win.settings";
        status_page_button.clicked.connect (on_status_action);

        power_button.clicked.connect (on_power_clicked);

        volume_down_button.clicked.connect (() => connection.send_forget (Webos.Commands.VOLUME_DOWN));
        volume_up_button.clicked.connect (() => connection.send_forget (Webos.Commands.VOLUME_UP));

        Gtk.Button[] repeating = {
            volume_down_button, volume_up_button,
            dpad_up_button, dpad_down_button, dpad_left_button, dpad_right_button,
        };
        foreach (var button in repeating) {
            repeat_while_held (button);
        }

        mute_button.clicked.connect (() => {
            muted = !muted;
            update_mute_icon ();
            var payload = new Json.Object ();
            payload.set_boolean_member ("mute", muted);
            connection.send_forget (Webos.Commands.SET_MUTE, payload);
        });

        channel_up_button.clicked.connect (() => connection.send_forget (Webos.Commands.CHANNEL_UP));
        channel_down_button.clicked.connect (() => connection.send_forget (Webos.Commands.CHANNEL_DOWN));

        dpad_up_button.clicked.connect (() => send_pointer_button ("UP"));
        dpad_down_button.clicked.connect (() => send_pointer_button ("DOWN"));
        dpad_left_button.clicked.connect (() => send_pointer_button ("LEFT"));
        dpad_right_button.clicked.connect (() => send_pointer_button ("RIGHT"));
        dpad_ok_button.clicked.connect (() => send_pointer_button ("ENTER"));
        back_button.clicked.connect (() => send_pointer_button ("BACK"));
        home_button.clicked.connect (() => send_pointer_button ("HOME"));
        quick_settings_button.clicked.connect (() => send_pointer_button ("MENU"));

        rewind_button.clicked.connect (() => connection.send_forget (Webos.Commands.MEDIA_REWIND));
        play_button.clicked.connect (() => connection.send_forget (Webos.Commands.MEDIA_PLAY));
        pause_button.clicked.connect (() => connection.send_forget (Webos.Commands.MEDIA_PAUSE));
        stop_button.clicked.connect (() => connection.send_forget (Webos.Commands.MEDIA_STOP));
        forward_button.clicked.connect (() => connection.send_forget (Webos.Commands.MEDIA_FAST_FORWARD));

        mode_toggle.notify["active"].connect (on_mode_changed);
        setup_touchpad ();

        keypad_dialog = new KeypadDialog ();
        keypad_dialog.key_pressed.connect (send_pointer_button);
        numbers_button.clicked.connect (() => keypad_dialog.present (this));

        wire_color_button (red_button, "red");
        wire_color_button (green_button, "green");
        wire_color_button (yellow_button, "yellow");
        wire_color_button (blue_button, "blue");

        text_entry.apply.connect (send_text_from_entry);
        text_entry.entry_activated.connect (send_text_from_entry);
        text_enter_row.activated.connect (() => {
            connection.send_forget (Webos.Commands.SEND_ENTER, new Json.Object ());
        });
        text_backspace_row.activated.connect (() => {
            var payload = new Json.Object ();
            payload.set_int_member ("count", 1);
            connection.send_forget (Webos.Commands.DELETE_CHARS, payload);
        });

        apps_retry_button.clicked.connect (() => load_apps ());

        app_flowbox.child_activated.connect ((child) => {
            var info = child.get_data<Webos.AppInfo> ("app-info");
            if (info != null) {
                launch_app (info.id);
            }
        });
    }

    private void repeat_while_held (Gtk.Button button) {
        var hold = new Gtk.GestureLongPress ();
        hold.pressed.connect (() => {
            // Claiming cancels the button's own click, so releasing does not send one more.
            hold.set_state (Gtk.EventSequenceState.CLAIMED);
            stop_repeat ();
            repeat_id = GLib.Timeout.add (REPEAT_MS, () => {
                if (!button.get_mapped ()) {
                    repeat_id = 0;
                    return GLib.Source.REMOVE;
                }
                button.clicked ();
                return GLib.Source.CONTINUE;
            });
            button.clicked ();
        });
        hold.end.connect (() => stop_repeat ());
        button.add_controller (hold);
    }

    private void stop_repeat () {
        if (repeat_id != 0) {
            GLib.Source.remove (repeat_id);
            repeat_id = 0;
        }
    }

    private void wire_color_button (Gtk.Button button, string color) {
        button.child = ColorDots.create (color);
        button.update_property (Gtk.AccessibleProperty.LABEL, button.tooltip_text, -1);
        button.clicked.connect (() => send_pointer_button (color.up ()));
    }

    private void setup_touchpad () {
        var drag = new Gtk.GestureDrag ();
        // Without this it rejects the second finger, also for the gesture grouped with it.
        drag.exclusive = true;
        drag.drag_begin.connect (on_touchpad_drag_begin);
        drag.drag_update.connect (on_touchpad_drag_update);
        drag.drag_end.connect (on_touchpad_drag_end);
        touchpad_area.add_controller (drag);

        // The only GTK gesture that takes two fingers and follows the point between them.
        two_fingers = new Gtk.GestureZoom ();
        two_fingers.begin.connect (on_two_fingers_begin);
        two_fingers.update.connect (on_two_fingers_update);
        touchpad_area.add_controller (two_fingers);
        two_fingers.group (drag);

        var scroll = new Gtk.EventControllerScroll (Gtk.EventControllerScrollFlags.BOTH_AXES);
        scroll.scroll.connect (on_touchpad_scroll);
        touchpad_area.add_controller (scroll);

        touchpad_area.set_can_focus (true);
        touchpad_area.set_focusable (true);
    }

    private void on_mode_changed (GLib.Object obj, GLib.ParamSpec pspec) {
        if (mode_toggle.active_name == "touchpad") {
            mode_stack.visible_child = touchpad_area;
            touchpad_area.grab_focus ();
        } else {
            mode_stack.visible_child = dpad_grid;
        }
    }

    private void on_touchpad_drag_begin (Gtk.GestureDrag gesture, double x, double y) {
        // Keep the page from scrolling while the finger moves the cursor.
        gesture.set_state (Gtk.EventSequenceState.CLAIMED);
        touchpad_dragged = false;
        // drag_update reports offsets from this point, not positions.
        touchpad_last_x = 0;
        touchpad_last_y = 0;
        pointer_ready ();
    }

    private void on_touchpad_drag_update (Gtk.GestureDrag gesture, double x, double y) {
        if (Gtk.drag_check_threshold (touchpad_area, 0, 0, (int) x, (int) y)) {
            touchpad_dragged = true;
        }
        if (two_fingers.is_recognized ()) {
            // Go on from here when only one finger is left.
            touchpad_last_x = (int) x;
            touchpad_last_y = (int) y;
        } else if (pointer != null && pointer.is_ready) {
            int dx = (int) x - touchpad_last_x;
            int dy = (int) y - touchpad_last_y;
            if (dx != 0 || dy != 0) {
                pointer.move (dx, dy);
                touchpad_last_x = (int) x;
                touchpad_last_y = (int) y;
            }
        }
    }

    private void on_touchpad_drag_end (Gtk.GestureDrag gesture, double x, double y) {
        if (!touchpad_dragged) {
            pointer?.click ();
        }
    }

    private bool on_touchpad_scroll (Gtk.EventControllerScroll controller, double dx, double dy) {
        // GTK scrolls down with positive dy, the TV with negative.
        var step = controller.get_unit () == Gdk.ScrollUnit.WHEEL ? 10 : 1;
        scroll_tv (dx * step, -dy * step);
        return true;
    }

    private void on_two_fingers_begin (Gtk.Gesture gesture, Gdk.EventSequence? sequence) {
        gesture.set_state (Gtk.EventSequenceState.CLAIMED);
        // Lifting the fingers must not click.
        touchpad_dragged = true;
        gesture.get_bounding_box_center (out fingers_x, out fingers_y);
    }

    private void on_two_fingers_update (Gtk.Gesture gesture, Gdk.EventSequence? sequence) {
        double x, y;
        if (!gesture.get_bounding_box_center (out x, out y)) {
            return;
        }
        // The page follows the fingers, as on a phone.
        scroll_tv (fingers_x - x, y - fingers_y);
        fingers_x = x;
        fingers_y = y;
    }

    private void scroll_tv (double dx, double dy) {
        // The TV takes whole steps, so keep the rest for the next event.
        scroll_x += dx;
        scroll_y += dy;
        var whole_x = (int) scroll_x;
        var whole_y = (int) scroll_y;
        if (whole_x != 0 || whole_y != 0) {
            pointer?.scroll (whole_x, whole_y);
            scroll_x -= whole_x;
            scroll_y -= whole_y;
        }
    }

    private void wire_actions () {
        var settings_action = new GLib.SimpleAction ("settings", null);
        settings_action.activate.connect (() => open_setup (app_settings.get_string ("tv-host") != ""));
        add_action (settings_action);

        var reconnect_action = new GLib.SimpleAction ("reconnect", null);
        reconnect_action.activate.connect (() => {
            var host = app_settings.get_string ("tv-host");
            if (host != "") {
                connect_to_tv (host);
            }
        });
        add_action (reconnect_action);

        var forget_action = new GLib.SimpleAction ("forget", null);
        forget_action.activate.connect (() => forget_pairing.begin ());
        add_action (forget_action);
    }

    private void wire_keybindings () {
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
                // back_button is always visible on the remote page, even in touchpad mode.
                if (visible_dialog != null || !back_button.get_mapped ()) {
                    return false;
                }
                // activate () waits 250 ms and drops the keys pressed meanwhile.
                button.clicked ();
                return true;
            })
        );
        controller.add_shortcut (shortcut);
    }

    public void connect_to_tv (string host, string mac = "", string name = "") {
        var busy = ui_state == UiState.CONNECTING || ui_state == UiState.PAIRING;
        var same_mac = mac == "" || mac == app_settings.get_string ("tv-mac");
        if (busy && same_mac && host == app_settings.get_string ("tv-host")) {
            return;
        }

        attempt.cancel ();
        attempt = new GLib.Cancellable ();
        connection.disconnect_ws ();
        pointer = null;
        expect_disconnect = false;
        waking = false;
        current_app_id = "";

        var effective_mac = mac;
        if (!Webos.Wol.is_mac (effective_mac)) {
            var found = Webos.Wol.lookup_mac (host);
            if (found != null) {
                effective_mac = found;
            } else if (host == app_settings.get_string ("tv-host")) {
                // A TV that is off is not in the ARP table: keep the saved MAC.
                effective_mac = app_settings.get_string ("tv-mac");
            }
        }
        if (name != "" || host != app_settings.get_string ("tv-host")) {
            app_settings.set_string ("tv-name", name);
        }
        if (host != app_settings.get_string ("tv-host")) {
            app_settings.set_string ("tv-wifi-mac", "");
        }
        app_settings.set_string ("tv-host", host);
        app_settings.set_string ("tv-mac", effective_mac);

        update_ui_state (UiState.CONNECTING, tv_label ());
        setup_dialog?.set_status (_ ("Connecting to %s…").printf (tv_label ()));
        GLib.debug ("mando: connecting to %s\n", host);

        do_websocket_connect (host, effective_mac);
    }

    private void do_websocket_connect (string host, string mac, int retries = 0) {
        var cancellable = attempt;
        connection.open.begin (host, cancellable, (obj, res) => {
            try {
                connection.open.end (res);
                GLib.debug ("mando: websocket open, register sent\n");
            } catch (GLib.Error e) {
                if (cancellable.is_cancelled ()) {
                    return;
                }
                GLib.debug ("mando: connect failed: %s\n", e.message);
                if (e is GLib.TlsError.BAD_CERTIFICATE) {
                    var warning = _ (
                        "This is not the TV you paired with. If you reset it, choose Forget Pairing and connect again."
                    );
                    close_connection (warning);
                    setup_dialog?.set_status (warning);
                } else if (mac != "") {
                    wake (host, _ ("The TV looks off."));
                } else if (waking) {
                    connect_later (host, 1, 0);
                } else if (retries > 0) {
                    connect_later (host, 3, retries - 1);
                } else {
                    var silent = e is GLib.IOError.TIMED_OUT || e is GLib.IOError.HOST_UNREACHABLE;
                    var message = silent
                        ? no_answer_message ()
                        : _ ("Could not reach %s: %s").printf (tv_label (), e.message);
                    update_ui_state (UiState.DISCONNECTED, message);
                    setup_dialog?.set_status (message);
                }
            }
        });
    }

    private void connect_later (string host, uint seconds, int retries) {
        var cancellable = attempt;
        GLib.Timeout.add_seconds (seconds, () => {
            if (!cancellable.is_cancelled ()) {
                if (waking) {
                    send_wake (host);
                }
                do_websocket_connect (host, "", retries);
            }
            return Source.REMOVE;
        });
    }

    // A TV that is off and one on another network look the same from here.
    private string no_answer_message () {
        return _ ("%s does not answer. It may be off or on another network.").printf (tv_label ());
    }

    // Does not wake the TV: someone may have just turned it off.
    private void reconnect () {
        attempt.cancel ();
        attempt = new GLib.Cancellable ();
        waking = false;
        update_ui_state (UiState.CONNECTING, _ ("Connection lost. Reconnecting…"));
        connect_later (connection.host, 1, 4);
    }

    private void on_registered () {
        update_ui_state (UiState.CONNECTED, "");
        volume = -1;
        connection.subscribe (Webos.Commands.GET_VOLUME);
        connection.subscribe (Webos.Commands.FOREGROUND_APP);
        connection.subscribe (Webos.Commands.POWER_STATE);

        apps_may_be_late = waking;
        load_apps ();
        load_inputs ();
        request_pointer ();
        find_tv_name.begin (connection.host);
        find_tv_mac.begin (connection.host);
    }

    // Android hides the ARP table, so ask the TV for the addresses that wake it.
    private async void find_tv_mac (string host) {
        if (Webos.Wol.is_mac (app_settings.get_string ("tv-mac"))) {
            return;
        }

        string[] macs = {};
        try {
            var info = yield connection.send (Webos.Commands.NETWORK_INFO);
            // The TV does not say which card it uses, so keep both.
            foreach (var card in new string[] { "wiredInfo", "wifiInfo" }) {
                if (info.has_member (card)) {
                    macs += info.get_object_member (card).get_string_member_with_default ("macAddress", "");
                }
            }
        } catch (GLib.Error e) {
            GLib.debug ("mando: TV MAC lookup failed: %s\n", e.message);
        }

        if (!save_macs (host, macs)) {
            // Some TVs refuse that request, but announce the address on the network.
            macs = {};
            try {
                foreach (var tv in yield Webos.Discovery.search (null, Webos.Discovery.DIAL_TARGET)) {
                    if (tv.host == host) {
                        macs += tv.mac;
                    }
                }
            } catch (GLib.Error e) {
                GLib.debug ("mando: TV MAC search failed: %s\n", e.message);
            }
            save_macs (host, macs);
        }
    }

    private bool save_macs (string host, string[] macs) {
        string[] valid = {};
        foreach (var mac in macs) {
            if (Webos.Wol.is_mac (mac)) {
                valid += mac.up ();
            }
        }
        if (valid.length == 0) {
            return false;
        }
        // The user may have changed the TV or typed an address meanwhile.
        if (host == app_settings.get_string ("tv-host") && !Webos.Wol.is_mac (app_settings.get_string ("tv-mac"))) {
            app_settings.set_string ("tv-mac", valid[0]);
            app_settings.set_string ("tv-wifi-mac", valid.length > 1 ? valid[1] : "");
        }
        return true;
    }

    private void send_wake (string host) {
        Webos.Wol.send (app_settings.get_string ("tv-mac"), host);
        Webos.Wol.send (app_settings.get_string ("tv-wifi-mac"), host);
    }

    private string tv_label () {
        var name = app_settings.get_string ("tv-name");
        return name != "" ? name : app_settings.get_string ("tv-host");
    }

    private async void find_tv_name (string host) {
        try {
            foreach (var tv in yield Webos.Discovery.search ()) {
                if (tv.host != host) {
                    continue;
                }
                var name = yield Webos.Discovery.fetch_tv_name (tv.location);
                if (name != null && host == app_settings.get_string ("tv-host")) {
                    app_settings.set_string ("tv-name", name);
                    if (ui_state == UiState.CONNECTED) {
                        status_content.label = tv_label ();
                        setup_dialog?.set_connected_tv (host, name);
                    }
                }
                return;
            }
        } catch (GLib.Error e) {
            GLib.debug ("mando: TV name lookup failed: %s\n", e.message);
        }
    }

    private void on_push (string uri, Json.Object payload) {
        if (uri == Webos.Commands.GET_VOLUME) {
            // Newer webOS versions nest the values and rename "muted".
            if (payload.has_member ("volumeStatus")) {
                var status = payload.get_object_member ("volumeStatus");
                muted = status.get_boolean_member_with_default ("muteStatus", muted);
                show_volume (status.get_int_member_with_default ("volume", volume));
            } else {
                muted = payload.get_boolean_member_with_default ("muted", muted);
                show_volume (payload.get_int_member_with_default ("volume", volume));
            }
            update_mute_icon ();
        } else if (uri == Webos.Commands.FOREGROUND_APP) {
            current_app_id = payload.get_string_member_with_default ("appId", "");
            rebuild_input_popover ();
            update_input_button ();
        } else if (uri == Webos.Commands.POWER_STATE) {
            on_power_state (
                payload.get_string_member_with_default ("state", ""),
                payload.get_string_member_with_default ("processing", "")
            );
        }
    }

    // In standby the TV still accepts connections, so being connected does not mean it is on.
    private void on_power_state (string state, string processing) {
        GLib.debug ("mando: power state: %s (%s)\n", state, processing);
        // While it turns off, the TV is still "Active" and "processing" says what comes next.
        var off = false;
        foreach (var name in new string[] { "Active Standby", "Suspend", "Power Off" }) {
            off = off || state == name || processing.contains (name);
        }
        if (off) {
            expect_disconnect = false;
            if (waking) {
                update_ui_state (UiState.CONNECTING, tv_label ());
            } else {
                update_ui_state (UiState.TV_OFF, "");
            }
        } else if (state != "" && !expect_disconnect) {
            waking = false;
            if (ui_state != UiState.CONNECTED) {
                update_ui_state (UiState.CONNECTED, "");
            }
        }
    }

    private void send_pointer_button (string key) {
        if (pointer_ready ()) {
            pointer.button (key);
        }
    }

    private bool pointer_ready () {
        if (pointer != null && pointer.is_ready) {
            return true;
        }
        stop_repeat ();
        show_toast (_ ("Reconnecting to the TV cursor. Try again in a second."));
        request_pointer ();
        return false;
    }

    private void send_text_from_entry () {
        var text = text_entry.get_text ();
        if (text == "") {
            return;
        }
        var payload = new Json.Object ();
        payload.set_string_member ("text", text);
        payload.set_int_member ("replace", 0);
        connection.send_forget (Webos.Commands.SEND_TEXT, payload);
        text_entry.set_text ("");
    }

    private void launch_app (string id) {
        var payload = new Json.Object ();
        payload.set_string_member ("id", id);
        connection.send_forget (Webos.Commands.LAUNCH_APP, payload);
    }

    private void on_status_action () {
        if (ui_state == UiState.TV_OFF) {
            wake_tv ();
            return;
        }

        var host = app_settings.get_string ("tv-host");
        if (host != "") {
            connect_to_tv (host, app_settings.get_string ("tv-mac"));
        } else {
            open_setup (false);
        }
    }

    private void on_power_clicked () {
        if (ui_state == UiState.CONNECTED) {
            turn_off_tv.begin ();
        } else if (ui_state == UiState.DISCONNECTED || ui_state == UiState.TV_OFF) {
            wake_tv ();
        }
    }

    private async bool confirm (string heading, string? body, string action) {
        var dialog = new Adw.AlertDialog (heading, body);
        dialog.add_response ("cancel", _ ("Cancel"));
        dialog.add_response ("confirm", action);
        dialog.set_response_appearance ("confirm", Adw.ResponseAppearance.DESTRUCTIVE);
        return (yield dialog.choose (this, null)) == "confirm";
    }

    private async void turn_off_tv () {
        if (yield confirm (_ ("Turn off the TV?"), null, _ ("Turn Off"))) {
            expect_disconnect = true;
            waking = false;
            update_ui_state (UiState.CONNECTING, tv_label ());
            try {
                yield connection.send (Webos.Commands.POWER_OFF);
            } catch (GLib.IOError.FAILED e) {
                expect_disconnect = false;
                update_ui_state (UiState.CONNECTED, "");
                show_toast (_ ("Could not turn off the TV: %s").printf (e.message));
                return;
            } catch (GLib.Error e) {
                GLib.debug ("mando: no answer to power off: %s\n", e.message);
            }
            // The TV takes a while to close the connection.
            update_ui_state (UiState.TV_OFF, "");
        }
    }

    private async void disconnect_tv () {
        var body = _ ("The TV stays paired, so you can connect again at any time.");
        if (yield confirm (_ ("Disconnect from %s?").printf (tv_label ()), body, _ ("Disconnect"))) {
            close_connection (_ ("Disconnected from %s.").printf (tv_label ()));
            status_page_button.label = _ ("Connect");
        }
    }

    private async void forget_pairing () {
        var body = _ ("To connect again, you will have to accept the pairing request on the TV.");
        if (yield confirm (_ ("Forget %s?").printf (tv_label ()), body, _ ("Forget"))) {
            Webos.Keyring.clear.begin (app_settings.get_string ("tv-host"));
            close_connection (_ ("Pairing removed. Set up your TV again."));
        }
    }

    private void close_connection (string message) {
        attempt.cancel ();
        waking = false;
        connection.disconnect_ws ();
        pointer = null;
        update_ui_state (UiState.DISCONNECTED, message);
    }

    private void wake_tv () {
        var mac = app_settings.get_string ("tv-mac");
        if (mac == "") {
            update_ui_state (
                UiState.DISCONNECTED,
                _ ("To turn the TV on from here, connect once while it is on, or add its MAC address in Settings.")
            );
            return;
        }

        wake (app_settings.get_string ("tv-host"), tv_label ());
    }

    // Tries to connect until the TV answers, because each model takes its own time to start.
    private void wake (string host, string message) {
        attempt.cancel ();
        attempt = new GLib.Cancellable ();
        connection.disconnect_ws ();
        expect_disconnect = false;
        waking = true;
        update_ui_state (UiState.CONNECTING, message);
        send_wake (host);
        connect_later (host, 1, 0);

        var cancellable = attempt;
        GLib.Timeout.add_seconds (WAKE_SECONDS, () => {
            if (cancellable.is_cancelled () || !waking) {
                return Source.REMOVE;
            }
            waking = false;
            if (ui_state == UiState.CONNECTING) {
                close_connection (no_answer_message ());
            }
            return Source.REMOVE;
        });
    }

    private void load_apps () {
        if (!connection.is_connected) {
            return;
        }
        apps_stack.visible_child_name = "spinner";

        connection.send.begin (Webos.Commands.LIST_APPS, null, (obj, res) => {
            try {
                var payload = connection.send.end (res);
                var node = new Json.Node (Json.NodeType.OBJECT);
                node.set_object (payload);
                var json = Json.to_string (node, false);
                GLib.debug ("mando: listApps: %s\n", json.length > 400 ? json.substring (0, 400) : json);
                if (!payload.has_member ("launchPoints")) {
                    show_no_apps ();
                    return;
                }
                var launch_points = payload.get_array_member ("launchPoints");
                var model = new GLib.ListStore (typeof (Webos.AppInfo));

                for (uint i = 0; i < launch_points.get_length (); i++) {
                    var item = launch_points.get_object_element (i);
                    var id = item.get_string_member_with_default ("id", "");
                    if (id == "") {
                        id = item.get_string_member_with_default ("appId", "");
                    }
                    if (id == "") {
                        continue;
                    }
                    var title = item.get_string_member_with_default ("title", id);
                    var icon = item.get_string_member_with_default ("largeIcon", "");
                    if (icon == "") {
                        icon = item.get_string_member_with_default ("icon", "");
                    }
                    app_titles[id] = title;
                    model.append (new Webos.AppInfo (id, title, icon));
                }

                app_flowbox.bind_model (model, make_app_tile);
                if (model.n_items > 0) {
                    apps_stack.visible_child_name = "apps";
                } else {
                    show_no_apps ();
                }
                rebuild_input_popover ();
                update_input_button ();
            } catch (GLib.Error e) {
                GLib.debug ("mando: listApps failed: %s\n", e.message);
                show_no_apps ();
            }
        });
    }

    // A TV that is starting accepts connections before it can list its apps, so ask once more.
    private void show_no_apps () {
        if (!apps_may_be_late) {
            apps_stack.visible_child_name = "empty";
            return;
        }
        apps_may_be_late = false;
        GLib.Timeout.add_seconds (5, () => {
            load_apps ();
            load_inputs ();
            return Source.REMOVE;
        });
    }

    private void load_inputs () {
        if (!connection.is_connected) {
            return;
        }

        connection.send.begin (Webos.Commands.EXTERNAL_INPUTS, null, (obj, res) => {
            try {
                var payload = connection.send.end (res);
                var devices = payload.has_member ("devices") ? payload.get_array_member ("devices") : null;
                var loaded = new GenericArray<TvInput> ();
                loaded.add (new TvInput (_ ("Live TV"), Webos.Commands.LIVE_TV_APP, "", true, true));

                var parsed = new GenericArray<TvInput> ();
                if (devices != null) {
                    for (uint i = 0; i < devices.get_length (); i++) {
                        var device = devices.get_object_element (i);
                        var input_id = device.get_string_member_with_default ("id", "");
                        var app_id = device.get_string_member_with_default ("appId", "");
                        if (input_id == "" || app_id == "") {
                            continue;
                        }
                        var label = device.get_string_member_with_default ("label", input_id);
                        if (label == "") {
                            label = input_id;
                        }
                        var connected = device.get_boolean_member_with_default ("connected", false);
                        parsed.add (new TvInput (label, app_id, input_id, connected, false));
                    }
                }

                for (int pass = 0; pass < 2; pass++) {
                    foreach (var input in parsed) {
                        var is_hdmi = input.input_id.has_prefix ("HDMI_");
                        if ((pass == 0) == is_hdmi) {
                            loaded.add (input);
                        }
                    }
                }

                inputs = loaded;
                rebuild_input_popover ();
                update_input_button ();
            } catch (GLib.Error e) {
                GLib.debug ("mando: getExternalInputList failed: %s\n", e.message);
            }
        });
    }

    private string input_label (TvInput input) {
        if (input.is_live) {
            var title = app_titles.get (input.app_id);
            if (title != null && title != "") {
                return title;
            }
        }
        return input.label;
    }

    private void update_input_button () {
        foreach (var input in inputs) {
            if (input.app_id == current_app_id) {
                input_button.label = input_label (input);
                return;
            }
        }
        input_button.label = _ ("Inputs");
    }

    private void rebuild_input_popover () {
        Gtk.Widget? child = input_listbox.get_first_child ();
        while (child != null) {
            var next = child.get_next_sibling ();
            input_listbox.remove (child);
            child = next;
        }

        foreach (var input in inputs) {
            var row = new Gtk.ListBoxRow ();
            row.selectable = false;
            row.activatable = true;
            var available = input.is_live || input.connected || input.app_id == current_app_id;
            row.sensitive = available;

            var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 10);
            box.margin_top = 8;
            box.margin_bottom = 8;
            box.margin_start = 10;
            box.margin_end = 10;

            var label = new Gtk.Label (input_label (input));
            label.hexpand = true;
            label.xalign = 0;
            label.ellipsize = Pango.EllipsizeMode.END;
            label.max_width_chars = 20;
            box.append (label);

            if (input.app_id == current_app_id) {
                box.append (new Gtk.Image.from_icon_name ("object-select-symbolic"));
            } else if (!available) {
                var unavailable = new Gtk.Label (_ ("Unavailable"));
                unavailable.add_css_class ("dim-label");
                unavailable.add_css_class ("caption");
                box.append (unavailable);
            }

            row.child = box;
            row.update_property (Gtk.AccessibleProperty.LABEL, input_label (input), -1);
            row.set_data<TvInput> ("input", input);
            input_listbox.append (row);
        }
    }

    private void on_input_row_activated (Gtk.ListBoxRow row) {
        var input = row.get_data<TvInput> ("input");
        if (input == null) {
            return;
        }
        switch_input (input);
    }

    private void switch_input (TvInput input) {
        input_popover.popdown ();
        if (input.app_id == current_app_id) {
            return;
        }
        if (input.is_live) {
            launch_app (input.app_id);
            return;
        }
        var payload = new Json.Object ();
        payload.set_string_member ("inputId", input.input_id);
        connection.send.begin (Webos.Commands.SWITCH_INPUT, payload, (obj, res) => {
            try {
                connection.send.end (res);
            } catch (GLib.Error e) {
                show_toast (_ ("Could not switch input: %s").printf (e.message));
            }
        });
    }

    private Gtk.Widget make_app_tile (GLib.Object item) {
        var info = (Webos.AppInfo) item;

        var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 8);
        box.margin_top = 12;
        box.margin_bottom = 12;
        box.halign = Gtk.Align.CENTER;

        var image = new Gtk.Image ();
        image.pixel_size = 64;
        image.icon_name = "application-x-executable-symbolic";

        var label = new Gtk.Label (info.title);
        label.ellipsize = Pango.EllipsizeMode.END;
        label.max_width_chars = 10;
        label.wrap = true;
        label.lines = 2;
        label.justify = Gtk.Justification.CENTER;

        box.append (image);
        box.append (label);

        var child = new Gtk.FlowBoxChild ();
        child.child = box;
        child.add_css_class ("app-tile");
        child.set_data<Webos.AppInfo> ("app-info", info);

        if (info.icon_url != "") {
            info.load_icon.begin ((obj, res) => {
                var texture = info.load_icon.end (res);
                if (texture != null) {
                    image.paintable = texture;
                }
            });
        }

        return child;
    }

    private void request_pointer () {
        pointer = null;
        connection.send.begin (Webos.Commands.POINTER_SOCKET, null, (obj, res) => {
            try {
                var payload = connection.send.end (res);
                var path = payload.get_string_member_with_default ("socketPath", "");
                GLib.debug ("mando: pointer socket path: '%s'\n", path);
                if (path == "") {
                    return;
                }
                var new_pointer = new Webos.Pointer ();
                new_pointer.open.begin (path, connection.fingerprint, (o2, r2) => {
                    try {
                        new_pointer.open.end (r2);
                        pointer = new_pointer;
                        GLib.debug ("mando: pointer socket open\n");
                    } catch (GLib.Error e) {
                        GLib.debug ("mando: pointer socket failed: %s\n", e.message);
                    }
                });
            } catch (GLib.Error e) {
                GLib.debug ("mando: pointer request failed: %s\n", e.message);
            }
        });
    }

    private void open_setup (bool settings) {
        if (setup_dialog == null) {
            setup_dialog = new SetupDialog ();
            setup_dialog.set_connected_tv (ui_state == UiState.CONNECTED ? connection.host : "", tv_label ());
            setup_dialog.connect_requested.connect ((host, mac, name) => {
                if (setup_dialog.visible) {
                    setup_dialog.close ();
                }
                connect_to_tv (host, mac, name);
            });
            setup_dialog.disconnect_requested.connect (() => disconnect_tv.begin ());
        }
        setup_dialog.prepare (
            settings ? _ ("Settings") : _ ("Set Up TV"),
            app_settings.get_string ("tv-host"),
            app_settings.get_string ("tv-mac"),
            tv_label ()
        );
        setup_dialog.set_status ("");
        setup_dialog.present (this);
    }

    private void update_ui_state (UiState state, string message) {
        ui_state = state;
        // The page of a TV that is off has its own button.
        power_button.visible = state != UiState.TV_OFF;
        var has_tv = app_settings.get_string ("tv-host") != "";
        ((GLib.SimpleAction) lookup_action ("reconnect")).set_enabled (has_tv);
        ((GLib.SimpleAction) lookup_action ("forget")).set_enabled (has_tv);
        setup_dialog?.set_connected_tv (state == UiState.CONNECTED ? connection.host : "", tv_label ());

        switch (state) {
            case UiState.CONNECTED:
                content_stack.visible_child = main_box;
                status_content.icon_name = "network-wireless-symbolic";
                status_content.label = tv_label ();
                power_button.tooltip_text = _ ("Power off");
                break;

            case UiState.CONNECTING:
                content_stack.visible_child = status_page;
                status_page.icon_name = "network-wireless-symbolic";
                var busy = _ ("Connecting…");
                if (waking) {
                    busy = _ ("Turning On…");
                } else if (expect_disconnect) {
                    busy = _ ("Turning Off…");
                }
                status_page.title = busy;
                status_page.description = GLib.Markup.escape_text (message);
                status_busy_box.visible = true;
                status_spinner_label.label = busy;
                status_page_button.visible = false;
                status_content.icon_name = "network-wireless-symbolic";
                status_content.label = busy;
                power_button.tooltip_text = _ ("Power");
                break;

            case UiState.PAIRING:
                content_stack.visible_child = status_page;
                status_page.icon_name = "dialog-password-symbolic";
                status_page.title = _ ("Confirm Pairing");
                status_page.description = GLib.Markup.escape_text (message);
                status_busy_box.visible = true;
                status_spinner_label.label = _ ("Waiting for you to accept…");
                status_page_button.visible = false;
                status_content.icon_name = "network-wireless-symbolic";
                status_content.label = _ ("Pairing…");
                power_button.tooltip_text = _ ("Power");
                break;

            case UiState.TV_OFF:
                content_stack.visible_child = status_page;
                status_page.icon_name = "system-shutdown-symbolic";
                status_page.title = _ ("The TV Is Off");
                status_page.description = GLib.Markup.escape_text (tv_label ());
                status_busy_box.visible = false;
                status_page_button.visible = true;
                status_page_button.label = _ ("Turn On");
                status_content.icon_name = "network-wireless-symbolic";
                status_content.label = tv_label ();
                power_button.tooltip_text = _ ("Power on");
                break;

            case UiState.DISCONNECTED:
            default:
                content_stack.visible_child = status_page;
                status_page.icon_name = "network-wireless-offline-symbolic";
                status_page.title = _ ("Not Connected");
                status_page.description = message != ""
                    ? GLib.Markup.escape_text (message)
                    : _ ("Connect to an LG webOS TV on your network.");
                status_busy_box.visible = false;
                status_page_button.visible = true;
                status_page_button.label = app_settings.get_string ("tv-host") != "" ? _ ("Retry") : _ ("Set Up TV");
                status_content.icon_name = "network-wireless-offline-symbolic";
                status_content.label = _ ("Not connected");
                power_button.tooltip_text = _ ("Power on");
                break;
        }
    }

    private void update_mute_icon () {
        if (muted) {
            mute_button.add_css_class ("suggested-action");
            mute_button.tooltip_text = _ ("Unmute");
        } else {
            mute_button.remove_css_class ("suggested-action");
            mute_button.tooltip_text = _ ("Mute");
        }
    }

    private void show_volume (int64 level) {
        // The first level only says where the TV was.
        if (volume >= 0 && level != volume) {
            volume_toast.title = _ ("Volume %d").printf ((int) level);
            toast_overlay.add_toast (volume_toast);
        }
        volume = level;
    }

    private void show_toast (string message) {
        var toast = new Adw.Toast (message);
        toast.timeout = 4;
        toast_overlay.add_toast (toast);
    }
}
