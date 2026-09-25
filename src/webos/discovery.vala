namespace Webos {
    /**
     * Discovers WebOS TVs on the local network via SSDP.
     * TVs answer to a M-SEARCH for urn:lge-com:service:webos-second-screen:1
     * with a LOCATION header pointing at their description document.
     */
    class Discovery {
        public const string SEARCH_TARGET = "urn:lge-com:service:webos-second-screen:1";
        public const int SEARCH_SECONDS = 6;

        public static async string[] search (GLib.Cancellable? cancellable = null) throws GLib.Error {
            var socket = new Socket (SocketFamily.IPV4, SocketType.DATAGRAM, SocketProtocol.UDP);
            try {
                socket.bind (
                    new InetSocketAddress (new InetAddress.any (SocketFamily.IPV4), (uint16) 0),
                    true
                );

                var msearch =
                    "M-SEARCH * HTTP/1.1\r\n" +
                    "HOST: 239.255.255.250:1900\r\n" +
                    "MAN: \"ssdp:discover\"\r\n" +
                    "MX: 3\r\n" +
                    "ST: " + SEARCH_TARGET + "\r\n\r\n";

                socket.send_to (
                    new InetSocketAddress (new InetAddress.from_string ("239.255.255.250"), 1900),
                    msearch.data,
                    cancellable
                );

                var found = new GenericArray<string> ();
                var deadline = GLib.get_monotonic_time () + SEARCH_SECONDS * 1000000L;
                var buffer = new uint8[4096];

                while (GLib.get_monotonic_time () < deadline) {
                    if (cancellable != null && cancellable.is_cancelled ()) {
                        break;
                    }

                    try {
                        socket.condition_timed_wait (GLib.IOCondition.IN, 500000, cancellable);
                    } catch (GLib.Error e) {
                        break;
                    }

                    SocketAddress sender;
                    ssize_t size;
                    try {
                        size = socket.receive_from (out sender, buffer, cancellable);
                    } catch (GLib.Error e) {
                        break;
                    }

                    if (size <= 0) {
                        continue;
                    }

                    buffer[size] = '\0';
                    var host = extract_host ((string) buffer);
                    if (host != "" && !contains (found, host)) {
                        found.add (host);
                    }
                }

                string[] result = new string[found.length];
                for (int i = 0; i < found.length; i++) {
                    result[i] = found[i];
                }
                return result;
            } finally {
                try {
                    socket.close ();
                } catch (GLib.Error e) {
                    // Ignore close errors.
                }
            }
        }

        private static bool contains (GenericArray<string> array, string value) {
            for (int i = 0; i < array.length; i++) {
                if (array[i] == value) {
                    return true;
                }
            }
            return false;
        }

        private static string extract_host (string response) {
            foreach (var line in response.split ("\r\n")) {
                var lowered = line.down ();
                if (lowered.has_prefix ("location:")) {
                    var location = line.substring (9).strip ();
                    var after_scheme = location.substring (location.index_of ("//") + 2);
                    var slash = after_scheme.index_of ("/");
                    var host_port = slash >= 0 ? after_scheme.substring (0, slash) : after_scheme;
                    var colon = host_port.index_of (":");
                    return colon >= 0 ? host_port.substring (0, colon) : host_port;
                }
            }
            return "";
        }
    }
}
