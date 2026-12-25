// TVs sign their own certificates, so Mando remembers the one seen when pairing.
namespace Webos.TvSocket {
    // Without a known certificate, older firmware may only offer the unencrypted port.
    public string[] urls (string host, string known_fingerprint) {
        string[] urls = { "wss://%s:3001".printf (host) };
        if (known_fingerprint == "") {
            urls += "ws://%s:3000".printf (host);
        }
        return urls;
    }

    // Fails before anything is sent when the certificate is not the known one.
    public async Soup.WebsocketConnection open (
        Soup.Session session, string url, string known_fingerprint,
        GLib.Cancellable? cancellable, out string fingerprint
    ) throws GLib.Error {
        fingerprint = "";
        var msg = new Soup.Message ("GET", url);
        msg.accept_certificate.connect (() => { return true; });
        var conn = yield session.websocket_connect_async (
            msg, null, new string[] {}, GLib.Priority.DEFAULT, cancellable
        );

        var certificate = msg.tls_peer_certificate;
        if (certificate != null) {
            fingerprint = GLib.Checksum.compute_for_data (
                GLib.ChecksumType.SHA256, certificate.certificate.data
            );
        }
        if (url.has_prefix ("wss:") && known_fingerprint != "" && fingerprint != known_fingerprint) {
            conn.close (Soup.WebsocketCloseCode.POLICY_VIOLATION, null);
            throw new GLib.TlsError.BAD_CERTIFICATE ("The TV certificate changed");
        }
        return conn;
    }
}
