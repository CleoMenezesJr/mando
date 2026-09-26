namespace Webos {
    /**
     * TV cursor / remote-button socket.
     *
     * The pointer socket is a second WebSocket whose URL comes from
     * `ssap://com.webos.service.networkinput/getPointerInputSocket`.
     * Messages are plain text of the form `<type><len> <payload>`, where
     * len is the payload length plus one (the space) — the same encoding
     * used by lgtv2 and friends.
     *
     *   b : button press  (payload e.g. KEY_ENTER, KEY_HOME, KEY_BACK, KEY_UP)
     *   d : relative drag (payload "dx,dy")
     *   c : click         (empty payload)
     */
    public class Pointer : GLib.Object {
        public signal void ready ();

        private Soup.Session session = new Soup.Session ();
        private Soup.WebsocketConnection? ws = null;

        public bool is_ready {
            get { return ws != null && ws.state == Soup.WebsocketState.OPEN; }
        }

        public async void open (string socket_path) throws GLib.Error {
            var msg = new Soup.Message ("GET", socket_path);
            msg.accept_certificate.connect (() => { return true; });
            ws = yield session.websocket_connect_async (msg, null, new string[] {}, GLib.Priority.DEFAULT, null);
            ws.closed.connect (() => { ws = null; });
            ws.error.connect (() => { ws = null; });
            ready ();
        }

        public void button (string key) {
            if (is_ready) {
                ws.send_text (build ("b", key));
            }
        }

        public void click () {
            if (is_ready) {
                ws.send_text (build ("c", ""));
            }
        }

        public void drag (int dx, int dy) {
            if (is_ready) {
                ws.send_text (build ("d", "%d,%d".printf (dx, dy)));
            }
        }

        private static string build (string type, string payload) {
            return type + (payload.length + 1).to_string () + " " + payload;
        }
    }
}
