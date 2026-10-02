namespace Webos {
    /**
     * A TV found on the local network via SSDP.
     */
    public class DiscoveredTv : GLib.Object {
        public string host { get; construct; }
        public string location { get; construct; }

        public DiscoveredTv (string host, string location) {
            Object (host: host, location: location);
        }
    }

    /**
     * Discovers WebOS TVs on the local network via SSDP.
     * TVs answer to a M-SEARCH for urn:lge-com:service:webos-second-screen:1
     * with a LOCATION header pointing at their description document, which
     * carries the friendly TV name.
     */
    class Discovery {
        public const string SEARCH_TARGET = "urn:lge-com:service:webos-second-screen:1";
        public const int SEARCH_SECONDS = 6;

        public static async DiscoveredTv[] search (GLib.Cancellable? cancellable = null) throws GLib.Error {
            var socket = new Socket (SocketFamily.IPV4, SocketType.DATAGRAM, SocketProtocol.UDP);

            // Non-blocking: we drain whatever arrived after each wait,
            // and must never block on receive when nothing arrived.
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
                "ST: " + SEARCH_TARGET + "\r\n\r\n";

            var multicast = new InetSocketAddress (new InetAddress.from_string ("239.255.255.250"), 1900);
            var found = new GenericArray<DiscoveredTv> ();
            var deadline = GLib.get_monotonic_time () + SEARCH_SECONDS * 1000000L;
            int64 next_send = 0;
            var buffer = new uint8[4096];

            while (GLib.get_monotonic_time () < deadline) {
                if (cancellable != null && cancellable.is_cancelled ()) {
                    break;
                }

                // Retransmit the M-SEARCH every 2 seconds; a single
                // datagram can be lost.
                var now = GLib.get_monotonic_time ();
                if (now >= next_send) {
                    try {
                        socket.send_to (multicast, msearch.data, cancellable);
                    } catch (GLib.Error e) {
                        break;
                    }
                    next_send = now + 2000000L;
                }

                // Wait briefly for incoming datagrams.
                try {
                    socket.condition_timed_wait (GLib.IOCondition.IN, 250000, cancellable);
                } catch (GLib.Error e) {
                    break;
                }

                // Drain everything that arrived.
                while (true) {
                    SocketAddress sender;
                    ssize_t size;
                    try {
                        size = socket.receive_from (out sender, buffer, cancellable);
                    } catch (GLib.Error e) {
                        break; // Nothing more to read right now.
                    }
                    if (size <= 0) {
                        break;
                    }
                    if (size >= buffer.length) {
                        size = buffer.length - 1;
                    }

                    buffer[size] = '\0';
                    var response = (string) buffer;
                    if (!is_webos_response (response)) {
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
                    found.add (new DiscoveredTv (host, location));
                }
            }

            socket.close ();

            DiscoveredTv[] result = new DiscoveredTv[found.length];
            for (int i = 0; i < found.length; i++) {
                result[i] = found[i];
            }
            return result;
        }

        /**
         * Fetches the TV's friendly name from its SSDP description document,
         * e.g. "LG webOS TV UJ6200". Returns null when unavailable.
         */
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

        private static string? extract_tag (string xml, string tag) {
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
            return xml.substring (start, end - start).strip ();
        }
    }
}
