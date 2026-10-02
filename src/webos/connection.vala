namespace Webos {
    /**
     * SSAP WebSocket connection to an LG WebOS TV.
     *
     * Flow:
     *   open(host)  -> wss://host:3001 (fallback ws://host:3000)
     *               -> register (pairingType PROMPT, client-key if known)
     *               -> TV shows "Allow?" prompt (pairing_required signal)
     *               -> "registered" message carries the client-key (registered signal)
     *   send(uri)   -> request/response with pending map + timeout
     *   subscribe(uri) -> push (uri, payload) signals
     */
    public class Connection : GLib.Object {
        public signal void registered (string client_key);
        public signal void pairing_required ();
        public signal void disconnected (string reason);
        public signal void push (string uri, Json.Object payload);

        public Soup.Session session = new Soup.Session ();

        public string host = "";

        private Soup.WebsocketConnection? ws = null;
        private string? client_key = null;
        private int seq = 0;
        private bool register_emitted_pairing = false;

        private HashTable<string, Pending> pending;
        private HashTable<string, string> uri_by_id;

        private class Pending {
            public unowned SourceFunc? callback;
            public Json.Object? result = null;
            public GLib.Error? error = null;
            public uint timeout_id = 0;
        }

        construct {
            pending = new HashTable<string, Pending> (GLib.str_hash, GLib.str_equal);
            uri_by_id = new HashTable<string, string> (GLib.str_hash, GLib.str_equal);
            session.user_agent = "%s/%s".printf (Config.APP_ID, Config.VERSION);
            session.timeout = 10;
        }

        public bool is_connected {
            get { return ws != null && ws.state == Soup.WebsocketState.OPEN; }
        }

        /**
         * Connects to the TV and starts registration. Returns after the
         * register request is sent; the outcome arrives via signals.
         */
        public async void open (string host) throws GLib.Error {
            this.host = host;
            register_emitted_pairing = false;
            client_key = yield Keyring.load (host);
            yield connect_ws ();
            send_register ();
        }

        private async void connect_ws () throws GLib.Error {
            Soup.WebsocketConnection? conn = null;
            GLib.Error last_error = null;

            string[] urls = {
                "wss://%s:3001".printf (host), // TVs from 2018 onwards
                "ws://%s:3000".printf (host),  // older firmware fallback
            };

            foreach (var url in urls) {
                try {
                    var msg = new Soup.Message ("GET", url);
                    // The TV uses a self-signed certificate.
                    msg.accept_certificate.connect (() => { return true; });
                    conn = yield session.websocket_connect_async (msg, null, new string[] {}, GLib.Priority.DEFAULT, null);
                    break;
                } catch (GLib.Error e) {
                    last_error = e;
                    conn = null;
                }
            }

            if (conn == null) {
                throw last_error != null ? last_error : new GLib.IOError.CONNECTION_REFUSED ("Could not reach the TV");
            }

            ws = conn;
            ws.message.connect (on_message);
            ws.closed.connect (() => { cleanup ("Connection closed"); });
            ws.error.connect ((e) => { cleanup (e.message); });
        }

        private void send_register () {
            var payload = new Json.Object ();
            payload.set_boolean_member ("forcePairing", false);
            payload.set_string_member ("pairingType", "PROMPT");
            if (client_key != null && client_key != "") {
                payload.set_string_member ("client-key", client_key);
            }
            var manifest = new Json.Object ();
            manifest.set_int_member ("manifestVersion", 1);
            manifest.set_string_member (
                "permissions",
                "LAUNCH,LAUNCH_WEBAPP,APP_TO_APP,CONTROL_AUDIO,CONTROL_DISPLAY," +
                "CONTROL_INPUT_JOYSTICK,CONTROL_INPUT_MEDIA_PLAYBACK,CONTROL_INPUT_MEDIA_RECORDING," +
                "CONTROL_INPUT_TEXT,CONTROL_INPUT_TV,CONTROL_POWER,READ_APP_STATUS," +
                "READ_CURRENT_CHANNEL,READ_INPUT_DEVICE_LIST,READ_INSTALLED_APPS," +
                "READ_NETWORK_STATE,READ_RUNNING_APPS,READ_TV_CHANNEL_LIST," +
                "READ_UPDATE_INFO,UPDATE_FROM_REMOTE_APP,WRITE_NOTIFICATION_TOAST,WRITE_SETTINGS"
            );
            payload.set_object_member ("manifest", manifest);
            payload.set_array_member ("signatures", new Json.Array ());

            var root = new Json.Object ();
            root.set_string_member ("type", "register");
            root.set_string_member ("id", "register_0");
            root.set_object_member ("payload", payload);

            ws.send_text (serialize (root));
        }

        private void on_message (int type, GLib.Bytes message) {
            // 1 == SOUP_WEBSOCKET_DATA_TEXT; the TV only sends text frames.
            if (type != 1 || message.get_size () == 0) {
                return;
            }

            // The parser takes an explicit length: bytes.get_data() is not
            // NUL-terminated and must never be resized in place.
            var raw = message.get_data ();
            var text = (string) raw;
            var parser = new Json.Parser ();
            try {
                parser.load_from_data (text, (ssize_t) message.get_size ());
            } catch (GLib.Error e) {
                return;
            }

            var root = parser.get_root ();
            if (root == null || root.get_node_type () != Json.NodeType.OBJECT) {
                return;
            }

            var obj = root.get_object ();
            var msg_type = obj.get_string_member_with_default ("type", "");
            var id = obj.get_string_member_with_default ("id", "");
            var payload = obj.get_object_member ("payload");

            switch (msg_type) {
                case "registered":
                    var key = payload != null ? payload.get_string_member ("client-key") : null;
                    if (key != null && key != "") {
                        client_key = key;
                        Keyring.save.begin (host, key);
                    }
                    registered (client_key ?? "");
                    break;

                case "error":
                    if (id == "register_0") {
                        // The pairing prompt is shown on the TV; keep waiting
                        // for the user to accept it.
                        if (!register_emitted_pairing) {
                            register_emitted_pairing = true;
                            pairing_required ();
                        }
                    } else {
                        complete_pending_error (
                            id,
                            payload != null ? payload.get_string_member_with_default ("message", "TV error") : "TV error"
                        );
                    }
                    break;

                case "response":
                    complete_pending (id, payload);
                    // Subscriptions answer with the current state once.
                    if (uri_by_id.contains (id) && payload != null) {
                        push (uri_by_id[id], payload);
                    }
                    break;

                case "push":
                    if (payload != null) {
                        push (uri_by_id.get (id) ?? "", payload);
                    }
                    break;
            }
        }

        /**
         * Sends a request and waits for the matching response.
         */
        public async Json.Object send (string uri, Json.Object? payload = null) throws GLib.Error {
            if (!is_connected) {
                throw new GLib.IOError.NOT_CONNECTED ("Not connected to the TV");
            }

            var id = "req-%d".printf (++seq);
            var p = new Pending ();
            p.callback = send.callback;
            pending[id] = p;
            uri_by_id[id] = uri;

            ws.send_text (serialize (build_request ("request", uri, id, payload)));

            p.timeout_id = GLib.Timeout.add_seconds (12, () => {
                p.timeout_id = 0;
                if (pending.get (id) == null) {
                    return Source.REMOVE;
                }
                pending.remove (id);
                uri_by_id.remove (id);
                p.error = new GLib.IOError.TIMED_OUT ("Request timed out");
                if (p.callback != null) {
                    p.callback ();
                }
                return Source.REMOVE;
            });

            yield;

            if (p.error != null) {
                throw p.error;
            }
            return p.result;
        }

        /**
         * Sends a request without waiting for its response.
         */
        public void send_forget (string uri, Json.Object? payload = null) {
            if (!is_connected) {
                return;
            }
            var id = "req-%d".printf (++seq);
            uri_by_id[id] = uri;
            ws.send_text (serialize (build_request ("request", uri, id, payload)));
        }

        /**
         * Subscribes to state changes; updates arrive via the push signal.
         */
        public void subscribe (string uri) {
            if (!is_connected) {
                return;
            }
            var id = "sub-%d".printf (++seq);
            uri_by_id[id] = uri;
            ws.send_text (serialize (build_request ("subscribe", uri, id, null)));
        }

        /**
         * Closes the connection deliberately.
         */
        public void disconnect_ws () {
            if (ws != null) {
                ws.close (1000, "bye");
                ws = null;
            }
        }

        private Json.Object build_request (string type, string uri, string id, Json.Object? payload) {
            var root = new Json.Object ();
            root.set_string_member ("type", type);
            root.set_string_member ("uri", uri);
            root.set_string_member ("id", id);
            root.set_object_member ("payload", payload ?? new Json.Object ());
            return root;
        }

        private string serialize (Json.Object obj) {
            var node = new Json.Node (Json.NodeType.OBJECT);
            node.set_object (obj);
            return Json.to_string (node, false);
        }

        private void complete_pending (string id, Json.Object? payload) {
            var p = pending.get (id);
            if (p == null) {
                return;
            }
            pending.remove (id);
            uri_by_id.remove (id);
            if (p.timeout_id != 0) {
                Source.remove (p.timeout_id);
                p.timeout_id = 0;
            }
            p.result = payload ?? new Json.Object ();
            if (p.callback != null) {
                p.callback ();
            }
        }

        private void complete_pending_error (string id, string message) {
            var p = pending.get (id);
            if (p == null) {
                return;
            }
            pending.remove (id);
            uri_by_id.remove (id);
            if (p.timeout_id != 0) {
                Source.remove (p.timeout_id);
                p.timeout_id = 0;
            }
            p.error = new GLib.IOError.FAILED (message);
            if (p.callback != null) {
                p.callback ();
            }
        }

        private void cleanup (string reason) {
            var had_connection = ws != null;
            ws = null;

            foreach (var id in pending.get_keys ()) {
                var p = pending.get (id);
                if (p.timeout_id != 0) {
                    Source.remove (p.timeout_id);
                }
                p.error = new GLib.IOError.CONNECTION_CLOSED (reason);
                if (p.callback != null) {
                    p.callback ();
                }
            }
            pending.remove_all ();
            uri_by_id.remove_all ();

            if (had_connection) {
                disconnected (reason);
            }
        }
    }

    /**
     * Stores the pairing client-key in the system keyring, per TV.
     */
    namespace Keyring {
        private GLib.HashTable<string, string> attributes (string host) {
            var attrs = new GLib.HashTable<string, string> (GLib.str_hash, GLib.str_equal);
            attrs["app"] = Config.APP_ID;
            attrs["tv-host"] = host;
            return attrs;
        }

        public async string? load (string host) {
            try {
                return yield Secret.password_lookupv (null, attributes (host), null);
            } catch (GLib.Error e) {
                return null;
            }
        }

        public async void save (string host, string key) {
            try {
                yield Secret.password_storev (
                    null, attributes (host), Secret.COLLECTION_DEFAULT,
                    "WebOS Remote pairing key", key, null
                );
            } catch (GLib.Error e) {
                warning ("Could not store pairing key: %s", e.message);
            }
        }

        public async void clear (string host) {
            try {
                yield Secret.password_clearv (null, attributes (host), null);
            } catch (GLib.Error e) {
                // Nothing to clear.
            }
        }
    }
}
