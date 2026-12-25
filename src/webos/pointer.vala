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
        private Soup.Session session = new Soup.Session ();
        private Soup.WebsocketConnection? ws = null;

        public bool is_ready {
            get { return ws != null && ws.state == Soup.WebsocketState.OPEN; }
        }

        public async void open (string socket_path, string fingerprint) throws GLib.Error {
            ws = yield TvSocket.open (session, socket_path, fingerprint, null, null);
            ws.closed.connect (() => { ws = null; });
            ws.error.connect (() => { ws = null; });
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

        public void move (int dx, int dy) {
            if (is_ready) {
                ws.send_text ("type:move\ndx:%d\ndy:%d\ndown:0\n\n".printf (dx, dy));
            }
        }

        public void scroll (int dx, int dy) {
            if (is_ready) {
                ws.send_text ("type:scroll\ndx:%d\ndy:%d\n\n".printf (dx, dy));
            }
        }
    }
}
