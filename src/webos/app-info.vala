namespace Webos {
    public class AppInfo : GLib.Object {
        // Shared, so the icons reuse a few connections to the TV.
        private static Soup.Session session = new Soup.Session ();

        public string id { get; construct; }
        public string title { get; construct; }
        public string icon_url { get; construct; }

        public AppInfo (string id, string title, string icon_url) {
            Object (id: id, title: title, icon_url: icon_url);
        }

        public async Gdk.Texture? load_icon () {
            if (icon_url == "") {
                return null;
            }

            try {
                var msg = new Soup.Message ("GET", icon_url);
                msg.accept_certificate.connect (() => { return true; });
                var bytes = yield session.send_and_read_async (msg, GLib.Priority.DEFAULT, null);
                if (msg.status_code != 200) {
                    return null;
                }
                return Gdk.Texture.from_bytes (bytes);
            } catch (GLib.Error e) {
                return null;
            }
        }
    }
}
