namespace Webos {
    /**
     * An installed TV app ("launch point") for the app grid.
     */
    public class AppInfo : GLib.Object {
        public string id { get; construct; }
        public string title { get; construct; }
        public string icon_url { get; construct; }

        public AppInfo (string id, string title, string icon_url) {
            Object (id: id, title: title, icon_url: icon_url);
        }

        /**
         * App icons are served from https://<tv>:3001 with the TV's
         * self-signed certificate, so they must be fetched manually.
         */
        public async Gdk.Paintable? load_icon () {
            if (icon_url == "") {
                return null;
            }

            var session = new Soup.Session ();
            try {
                var msg = new Soup.Message ("GET", icon_url);
                msg.accept_certificate.connect (() => { return true; });
                var bytes = yield session.send_and_read_async (msg, GLib.Priority.DEFAULT, null);
                if (msg.status_code != 200) {
                    return null;
                }
                return new Gdk.Texture.from_bytes (bytes);
            } catch (GLib.Error e) {
                return null;
            }
        }
    }
}
