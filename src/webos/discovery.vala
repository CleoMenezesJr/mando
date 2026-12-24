namespace Webos {
    public class DiscoveredTv : GLib.Object {
        public string host { get; construct; }
        public string location { get; construct; }
        public string mac { get; construct; }

        public DiscoveredTv (string host, string location, string mac) {
            Object (host: host, location: location, mac: mac);
        }
    }

    class Discovery {
        public const string SEARCH_TARGET = "urn:lge-com:service:webos-second-screen:1";
        // Answers to this one carry the MAC address that wakes the TV.
        public const string DIAL_TARGET = "urn:dial-multiscreen-org:service:dial:1";
        public const int SEARCH_SECONDS = 6;

        public static async DiscoveredTv[] search (
            GLib.Cancellable? cancellable = null, string target = SEARCH_TARGET
        ) throws GLib.Error {
            var socket = new Socket (SocketFamily.IPV4, SocketType.DATAGRAM, SocketProtocol.UDP);

            socket.set_blocking (false);
            try {
                socket.bind (
                    new InetSocketAddress (new InetAddress.any (SocketFamily.IPV4), (uint16) 0),
                    true
                );
            } catch (GLib.Error e) {
                socket.close ();
                throw e;
            }

            var msearch =
                "M-SEARCH * HTTP/1.1\r\n" +
                "HOST: 239.255.255.250:1900\r\n" +
                "MAN: \"ssdp:discover\"\r\n" +
                "MX: 2\r\n" +
                "ST: " + target + "\r\n\r\n";

            var multicast = new InetSocketAddress (new InetAddress.from_string ("239.255.255.250"), 1900);
            var found = new GenericArray<DiscoveredTv> ();
            var deadline = GLib.get_monotonic_time () + SEARCH_SECONDS * 1000000L;
            int64 next_send = 0;
            var buffer = new uint8[4096];

            while (GLib.get_monotonic_time () < deadline) {
                if (cancellable != null && cancellable.is_cancelled ()) {
                    break;
                }

                // A single datagram can be lost, so ask again every 2 seconds.
                var now = GLib.get_monotonic_time ();
                if (now >= next_send) {
                    try {
                        socket.send_to (multicast, msearch.data, cancellable);
                    } catch (GLib.Error e) {
                        break;
                    }
                    next_send = now + 2000000L;
                }

                GLib.Timeout.add (100, search.callback);
                yield;

                while (true) {
                    SocketAddress sender;
                    ssize_t size;
                    try {
                        size = socket.receive_from (out sender, buffer, cancellable);
                    } catch (GLib.Error e) {
                        break;
                    }
                    if (size <= 0) {
                        break;
                    }
                    if (size >= buffer.length) {
                        size = buffer.length - 1;
                    }

                    buffer[size] = '\0';
                    var response = (string) buffer;
                    if (!is_webos_response (response) && !response.down ().contains (target)) {
                        continue;
                    }

                    var location = extract_header (response, "location");
                    var host = host_from_url (location);
                    if (host == "") {
                        continue;
                    }
                    if (contains_host (found, host)) {
                        continue;
                    }
                    found.add (new DiscoveredTv (host, location, wake_mac (response)));
                }
            }

            socket.close ();

            DiscoveredTv[] result = new DiscoveredTv[found.length];
            for (int i = 0; i < found.length; i++) {
                result[i] = found[i];
            }
            return result;
        }

        public static async string? fetch_tv_name (string location) {
            var session = new Soup.Session ();
            session.timeout = 5;
            try {
                var msg = new Soup.Message ("GET", location);
                msg.accept_certificate.connect (() => { return true; });
                var bytes = yield session.send_and_read_async (msg, GLib.Priority.DEFAULT, null);
                if (msg.status_code != 200) {
                    return null;
                }

                // Copy into an owned, NUL-terminated buffer: bytes.get_data()
                // is unowned and must never be resized in place.
                var raw = bytes.get_data ();
                var size = bytes.get_size ();
                var copy = new uint8[size + 1];
                for (int i = 0; i < size; i++) {
                    copy[i] = raw[i];
                }
                copy[size] = '\0';
                var xml = (string) copy;

                var name = extract_tag (xml, "friendlyName");
                if (name == null || name == "") {
                    name = extract_tag (xml, "modelName");
                }
                return name != null && name != "" ? name : null;
            } catch (GLib.Error e) {
                return null;
            }
        }

        private static bool is_webos_response (string response) {
            var lowered = response.down ();
            return lowered.contains ("webos-second-screen") || lowered.contains ("lge-com");
        }

        // The header looks like "WAKEUP: MAC=aa:bb:cc:dd:ee:ff;Timeout=60".
        public static string wake_mac (string response) {
            foreach (var part in extract_header (response, "wakeup").split (";")) {
                if (part.strip ().down ().has_prefix ("mac=")) {
                    return part.strip ().substring (4);
                }
            }
            return "";
        }

        private static bool contains_host (GenericArray<DiscoveredTv> array, string host) {
            for (int i = 0; i < array.length; i++) {
                if (array[i].host == host) {
                    return true;
                }
            }
            return false;
        }

        private static string extract_header (string response, string header) {
            foreach (var line in response.split ("\r\n")) {
                var lowered = line.down ();
                if (lowered.has_prefix (header + ":")) {
                    return line.substring (header.length + 1).strip ();
                }
            }
            return "";
        }

        private static string host_from_url (string url) {
            if (url == "") {
                return "";
            }
            var after_scheme = url.substring (url.index_of ("//") + 2);
            var slash = after_scheme.index_of ("/");
            var host_port = slash >= 0 ? after_scheme.substring (0, slash) : after_scheme;
            var colon = host_port.index_of (":");
            return colon >= 0 ? host_port.substring (0, colon) : host_port;
        }

        public static string? extract_tag (string xml, string tag) {
            var open = "<" + tag + ">";
            var close = "</" + tag + ">";
            var start = xml.index_of (open);
            if (start < 0) {
                return null;
            }
            start += open.length;
            var end = xml.index_of (close, start);
            if (end < 0) {
                return null;
            }
            // "&amp;" goes last, so that "&amp;lt;" becomes "&lt;" and not "<".
            return xml.substring (start, end - start).strip ()
                .replace ("&lt;", "<").replace ("&gt;", ">")
                .replace ("&quot;", "\"").replace ("&apos;", "'")
                .replace ("&amp;", "&");
        }
    }
}
