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
        public async void open (string host, GLib.Cancellable cancellable) throws GLib.Error {
            var key = yield Keyring.load (host);
            var conn = yield connect_ws (host, cancellable);
            cancellable.set_error_if_cancelled ();

            this.host = host;
            client_key = key;
            register_emitted_pairing = false;
            ws = conn;
            ws.message.connect (on_message);
            ws.closed.connect (() => { cleanup ("Connection closed"); });
            ws.error.connect ((e) => { cleanup (e.message); });
            send_register ();
        }

        private async Soup.WebsocketConnection connect_ws (string host, GLib.Cancellable cancellable) throws GLib.Error {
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
                    conn = yield session.websocket_connect_async (
                        msg, null, new string[] {}, GLib.Priority.DEFAULT, cancellable
                    );
                    break;
                } catch (GLib.Error e) {
                    last_error = e;
                    conn = null;
                }
            }

            if (conn == null) {
                throw last_error != null ? last_error : new GLib.IOError.CONNECTION_REFUSED ("Could not reach the TV");
            }

            return conn;
        }

        private void send_register () {
            var payload = new Json.Object ();
            payload.set_boolean_member ("forcePairing", false);
            payload.set_string_member ("pairingType", "PROMPT");
            if (client_key != null && client_key != "") {
                payload.set_string_member ("client-key", client_key);
            }

            string[] signed_permissions = {
                "TEST_SECURE",
                "CONTROL_INPUT_TEXT",
                "CONTROL_MOUSE_AND_KEYBOARD",
                "READ_INSTALLED_APPS",
                "READ_LGE_SDX",
                "READ_NOTIFICATIONS",
                "SEARCH",
                "WRITE_SETTINGS",
                "WRITE_NOTIFICATION_ALERT",
                "CONTROL_POWER",
                "READ_CURRENT_CHANNEL",
                "READ_RUNNING_APPS",
                "READ_UPDATE_INFO",
                "UPDATE_FROM_REMOTE_APP",
                "READ_LGE_TV_INPUT_EVENTS",
                "READ_TV_CURRENT_TIME"
            };
            var signed = new Json.Object ();
            signed.set_string_member ("created", "20140509");
            signed.set_string_member ("appId", "com.lge.test");
            signed.set_string_member ("vendorId", "com.lge");
            var app_names = new Json.Object ();
            app_names.set_string_member ("", "LG Remote App");
            app_names.set_string_member ("ko-KR", "리모컨 앱");
            app_names.set_string_member ("zxx-XX", "ЛГ Rэмotэ AПП");
            signed.set_object_member ("localizedAppNames", app_names);
            var vendor_names = new Json.Object ();
            vendor_names.set_string_member ("", "LG Electronics");
            signed.set_object_member ("localizedVendorNames", vendor_names);
            signed.set_array_member ("permissions", string_array (signed_permissions));
            signed.set_string_member ("serial", "2f930e2d2cfe083771f68e4fe7bb07");

            string[] permissions = {
                "LAUNCH",
                "LAUNCH_WEBAPP",
                "APP_TO_APP",
                "CLOSE",
                "TEST_OPEN",
                "TEST_PROTECTED",
                "CONTROL_AUDIO",
                "CONTROL_DISPLAY",
                "CONTROL_INPUT_JOYSTICK",
                "CONTROL_INPUT_MEDIA_RECORDING",
                "CONTROL_INPUT_MEDIA_PLAYBACK",
                "CONTROL_INPUT_TV",
                "CONTROL_INPUT_TEXT",
                "CONTROL_MOUSE_AND_KEYBOARD",
                "CONTROL_POWER",
                "READ_APP_STATUS",
                "READ_CURRENT_CHANNEL",
                "READ_INPUT_DEVICE_LIST",
                "READ_INSTALLED_APPS",
                "READ_NETWORK_STATE",
                "READ_RUNNING_APPS",
                "READ_TV_CHANNEL_LIST",
                "WRITE_NOTIFICATION_TOAST",
                "READ_POWER_STATE",
                "READ_COUNTRY_INFO",
                "READ_SETTINGS",
                "CONTROL_TV_SCREEN",
                "CONTROL_TV_STANBY",
                "CONTROL_FAVORITE_GROUP",
                "CONTROL_USER_INFO",
                "CHECK_BLUETOOTH_DEVICE",
                "CONTROL_BLUETOOTH",
                "CONTROL_TIMER_INFO",
                "STB_INTERNAL_CONNECTION",
                "CONTROL_RECORDING",
                "READ_RECORDING_STATE",
                "WRITE_RECORDING_LIST",
                "READ_RECORDING_LIST",
                "READ_RECORDING_SCHEDULE",
                "READ_STORAGE_DEVICE_LIST",
                "READ_TV_PROGRAM_INFO",
                "CONTROL_BOX_CHANNEL",
                "READ_TV_ACR_AUTH_TOKEN",
                "READ_TV_CONTENT_STATE",
                "READ_TV_CURRENT_TIME",
                "ADD_LAUNCHER_CHANNEL",
                "SET_CHANNEL_SKIP",
                "RELEASE_CHANNEL_SKIP",
                "CONTROL_CHANNEL_BLOCK",
                "DELETE_SELECT_CHANNEL",
                "CONTROL_CHANNEL_GROUP",
                "SCAN_TV_CHANNELS",
                "CONTROL_TV_POWER",
                "CONTROL_WOL"
            };

            var signature = new Json.Object ();
            signature.set_int_member ("signatureVersion", 1);
            signature.set_string_member ("signature",
                "eyJhbGdvcml0aG0iOiJSU0EtU0hBMjU2Iiwia2V5SWQiOiJ0ZXN0LXNpZ25pbmctY2VydCIsInNpZ25hdHVyZVZlcnNpb24iOjF9." +
                "hrVRgjCwXVvE2OOSpDZ58hR+59aFNwYDyjQgKk3auukd7pcegmE2CzPCa0bJ0ZsRAcKkCTJrWo5iDzNhMBWRyaMOv5zWSrthlf7G128qvIlpMT0YNY+n/FaOHE73uLrS/g7swl3/qH/BGFG2Hu4RlL48eb3lLKqTt2xKHdCs6Cd4RMfJPYnzgvI4BNrFUKsjkcu+WD4OO2A27Pq1n50cMchmcaXadJhGrOqH5YmHdOCj5NSHzJYrsW0HPlpuAx/ECMeIZYDh6RMqaFM2DXzdKX9NmmyqzJ3o/0lkk/N97gfVRLW5hA29yeAwaCViZNCP8iC9aO0q9fQojoa7NQnAtw=="
            );
            var signatures = new Json.Array ();
            signatures.add_object_element (signature);

            var manifest = new Json.Object ();
            manifest.set_int_member ("manifestVersion", 1);
            manifest.set_string_member ("appVersion", "1.1");
            manifest.set_object_member ("signed", signed);
            manifest.set_array_member ("permissions", string_array (permissions));
            manifest.set_array_member ("signatures", signatures);
            payload.set_object_member ("manifest", manifest);

            var root = new Json.Object ();
            root.set_string_member ("type", "register");
            root.set_string_member ("id", "register_0");
            root.set_object_member ("payload", payload);

            GLib.debug ("mando: register sent\n");
            ws.send_text (serialize (root));
        }

        private Json.Array string_array (string[] values) {
            var array = new Json.Array ();
            foreach (var value in values) {
                array.add_string_element (value);
            }
            return array;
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
                    handle_registered (payload);
                    break;

                case "error":
                    GLib.debug ("mando: error message id=%s payload=%s\n",
                        id,
                        payload != null ? Json.to_string (payload_node (payload), false) : "(null)"
                    );
                    if (id == "register_0") {
                        fail_registration (
                            obj.get_string_member_with_default ("error", "Pairing failed")
                        );
                    } else {
                        complete_pending_error (
                            id,
                            obj.get_string_member_with_default ("error", "TV error")
                        );
                    }
                    break;

                case "response":
                    if (id == "register_0") {
                        var key = payload != null ? payload.get_string_member_with_default ("client-key", "") : "";
                        if (key != "") {
                            handle_registered (payload);
                        } else if (!register_emitted_pairing) {
                            // Interim response: the TV is showing a pairing prompt.
                            register_emitted_pairing = true;
                            pairing_required ();
                        }
                        break;
                    }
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

        private void handle_registered (Json.Object? payload) {
            var key = payload != null ? payload.get_string_member_with_default ("client-key", "") : "";
            if (key != "" && key != client_key) {
                client_key = key;
                Keyring.save.begin (host, key);
            }
            registered (client_key ?? "");
        }

        private void fail_registration (string reason) {
            var sock = ws;
            ws = null;
            if (sock != null) {
                sock.close (1000, "register failed");
            }
            disconnected (reason);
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
            cleanup ("Connection closed");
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

        private Json.Node payload_node (Json.Object payload) {
            var node = new Json.Node (Json.NodeType.OBJECT);
            node.set_object (payload);
            return node;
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
                    "Mando pairing key", key, null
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
