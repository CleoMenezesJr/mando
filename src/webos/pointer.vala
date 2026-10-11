namespace Webos {
    /**
     * TV cursor / remote-button socket.
     *
     * The pointer socket is a second WebSocket whose URL comes from
     * `ssap://com.webos.service.networkinput/getPointerInputSocket`.
     * Messages are newline-delimited `key:value` pairs terminated by a
     * blank line, e.g.:
     *
     *   type:button\nname:HOME\n\n
     *   type:move\ndx:10\ndy:0\ndown:0\n\n
     *   type:click\n\n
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

        public void button (string name) {
            if (is_ready) {
                ws.send_text ("type:button\nname:%s\n\n".printf (name));
            }
        }

        public void click () {
            if (is_ready) {
                ws.send_text ("type:click\n\n");
            }
        }

        public void move (int dx, int dy, bool down = false) {
            if (is_ready) {
                ws.send_text ("type:move\ndx:%d\ndy:%d\ndown:%d\n\n".printf (dx, dy, down ? 1 : 0));
            }
        }

        public void scroll (int dx, int dy) {
            if (is_ready) {
                ws.send_text ("type:scroll\ndx:%d\ndy:%d\n\n".printf (dx, dy));
            }
        }
    }
}
