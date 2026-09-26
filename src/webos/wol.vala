namespace Webos {
    /**
     * Wake-on-LAN for powering the TV on, plus MAC lookup from the ARP table
     * so the packet can be prepared automatically after pairing.
     *
     * Note: the TV must have "Mobile TV On" / "Turn on via Wi-Fi" enabled
     * (General -> Devices -> TV Management).
     */
    class Wol {
        /**
         * Sends a magic packet to the broadcast address and, when known,
         * directly to the TV address.
         */
        public static void send (string mac, string? tv_host = null) {
            var packet = magic_packet (mac);
            if (packet == null) {
                return;
            }

            var socket = create_socket ();
            if (socket == null) {
                return;
            }

            foreach (var target in targets (tv_host)) {
                try {
                    socket.send_to (target, packet, null);
                } catch (GLib.Error e) {
                    warning ("Wake-on-LAN send failed: %s", e.message);
                }
            }

            try {
                socket.close ();
            } catch (GLib.Error e) {
                // Ignore close errors.
            }
        }

        /**
         * Looks up the MAC address of `ip` in the ARP table, if available.
         */
        public static string? lookup_mac (string ip) {
            if (ip == "") {
                return null;
            }

            var file = GLib.File.new_for_path ("/proc/net/arp");
            try {
                var stream = file.read ();
                var reader = new DataInputStream (stream);
                string line;
                while ((line = reader.read_line (null)) != null) {
                    var fields = compact (line.split (" "));
                    if (fields.length < 4) {
                        continue;
                    }
                    if (fields[0] == ip && is_mac (fields[3])) {
                        return fields[3].up ();
                    }
                }
            } catch (GLib.Error e) {
                // No ARP table access; the user can type the MAC manually.
            }
            return null;
        }

        private static uint8[]? magic_packet (string mac) {
            var clean = mac.replace (":", "").replace ("-", "").down ();
            if (clean.length != 12) {
                return null;
            }

            var packet = new uint8[102];
            for (int i = 0; i < 6; i++) {
                packet[i] = 0xff;
            }
            for (int i = 0; i < 16; i++) {
                for (int j = 0; j < 6; j++) {
                    packet[6 + i * 6 + j] = hex_byte (clean.substring (j * 2, 2));
                }
            }
            return packet;
        }

        private static uint8 hex_byte (string hex) {
            return (uint8) (hex_value (hex[0]) * 16 + hex_value (hex[1]));
        }

        private static uint8 hex_value (char c) {
            if (c >= '0' && c <= '9') {
                return c - '0';
            }
            if (c >= 'a' && c <= 'f') {
                return c - 'a' + 10;
            }
            if (c >= 'A' && c <= 'F') {
                return c - 'A' + 10;
            }
            return 0;
        }

        private static Socket? create_socket () {
            Socket socket;
            try {
                socket = new Socket (SocketFamily.IPV4, SocketType.DATAGRAM, SocketProtocol.UDP);
            } catch (GLib.Error e) {
                return null;
            }
            try {
                // SOL_SOCKET=1, SO_BROADCAST=6 on Linux: needed for 255.255.255.255.
                socket.set_option (1, 6, 1);
            } catch (GLib.Error e) {
                // Unicast targets still work without the broadcast flag.
            }
            return socket;
        }

        private static SocketAddress[] targets (string? tv_host) {
            var list = new GenericArray<SocketAddress> ();
            var broadcast = new InetAddress.from_string ("255.255.255.255");
            if (broadcast != null) {
                list.add (new InetSocketAddress (broadcast, 9));
                list.add (new InetSocketAddress (broadcast, 7));
            }
            if (tv_host != null && tv_host != "") {
                try {
                    var host_addr = new InetAddress.from_string (tv_host);
                    if (host_addr != null && host_addr.family == SocketFamily.IPV4) {
                        list.add (new InetSocketAddress (host_addr, 9));
                    }
                } catch (GLib.Error e) {
                    // Not a literal IP; skip the unicast target.
                }
            }
            SocketAddress[] result = new SocketAddress[list.length];
            for (int i = 0; i < list.length; i++) {
                result[i] = list[i];
            }
            return result;
        }

        private static bool is_mac (string value) {
            var clean = value.replace (":", "").replace ("-", "");
            if (clean.length != 12) {
                return false;
            }
            foreach (var c in clean.to_utf8 ()) {
                if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F'))) {
                    return false;
                }
            }
            return true;
        }

        private static string[] compact (string[] fields) {
            var list = new GenericArray<string> ();
            foreach (var field in fields) {
                if (field != "") {
                    list.add (field);
                }
            }
            string[] result = new string[list.length];
            for (int i = 0; i < list.length; i++) {
                result[i] = list[i];
            }
            return result;
        }
    }
}
