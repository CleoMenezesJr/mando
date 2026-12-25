// Plays a TV on this computer, then an impostor with another certificate.
Soup.Server serve (GLib.TlsCertificate? certificate, out string url) throws GLib.Error {
    var server = new Soup.Server ("server-header", null);
    server.add_websocket_handler (null, null, null, () => {});
    if (certificate != null) {
        server.set_tls_certificate (certificate);
    }
    server.listen_local (0, certificate != null ? Soup.ServerListenOptions.HTTPS : 0);
    var port = server.get_uris ().data.get_port ();
    url = "%s://127.0.0.1:%d/".printf (certificate != null ? "wss" : "ws", port);
    return server;
}

GLib.TlsCertificate make_certificate (string dir, string name) throws GLib.Error {
    var key = GLib.Path.build_filename (dir, name + ".key");
    var cert = GLib.Path.build_filename (dir, name + ".crt");
    int status;
    GLib.Process.spawn_sync (
        null,
        { "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2",
          "-subj", "/CN=" + name, "-keyout", key, "-out", cert },
        null, GLib.SpawnFlags.SEARCH_PATH | GLib.SpawnFlags.STDERR_TO_DEV_NULL, null, null, null, out status
    );
    assert (status == 0);
    var result = new GLib.TlsCertificate.from_files (cert, key);
    GLib.FileUtils.unlink (key);
    GLib.FileUtils.unlink (cert);
    return result;
}

async void run () throws GLib.Error {
    var dir = GLib.DirUtils.make_tmp ("mando-XXXXXX");
    string tv_url, impostor_url, plain_url;
    var tv = serve (make_certificate (dir, "tv"), out tv_url);
    var impostor = serve (make_certificate (dir, "impostor"), out impostor_url);
    var plain = serve (null, out plain_url);
    GLib.DirUtils.remove (dir);

    var session = new Soup.Session ();
    string known, seen;
    yield Webos.TvSocket.open (session, tv_url, "", null, out known);
    assert (known.length == 64);
    yield Webos.TvSocket.open (session, tv_url, known, null, out seen);
    assert (seen == known);

    var refused = false;
    try {
        yield Webos.TvSocket.open (session, impostor_url, known, null, out seen);
    } catch (GLib.TlsError.BAD_CERTIFICATE e) {
        refused = true;
    }
    assert (refused);

    yield Webos.TvSocket.open (session, plain_url, "", null, out seen);
    assert (seen == "");

    tv.disconnect ();
    impostor.disconnect ();
    plain.disconnect ();
}

int main () {
    if (GLib.Environment.find_program_in_path ("openssl") == null) {
        return 77;
    }

    // A known certificate must rule out the unencrypted port.
    assert (Webos.TvSocket.urls ("tv", "").length == 2);
    assert (Webos.TvSocket.urls ("tv", "abc").length == 1);
    assert (Webos.TvSocket.urls ("tv", "abc")[0].has_prefix ("wss://"));

    var loop = new GLib.MainLoop ();
    run.begin ((obj, res) => {
        try {
            run.end (res);
        } catch (GLib.Error e) {
            error ("%s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
    return 0;
}
