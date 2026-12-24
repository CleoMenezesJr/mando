// These names belong to LG: renaming the app must never change them.
void main () {
    assert (Webos.Discovery.SEARCH_TARGET == "urn:lge-com:service:webos-second-screen:1");
    assert (Webos.Commands.LIST_APPS == "ssap://com.webos.applicationManager/listLaunchPoints");
    assert (Webos.Commands.FOREGROUND_APP == "ssap://com.webos.applicationManager/getForegroundAppInfo");
    assert (Webos.Commands.SEND_TEXT == "ssap://com.webos.service.ime/insertText");
    assert (Webos.Commands.SEND_ENTER == "ssap://com.webos.service.ime/sendEnterKey");
    assert (Webos.Commands.DELETE_CHARS == "ssap://com.webos.service.ime/deleteCharacters");
    assert (Webos.Commands.POINTER_SOCKET == "ssap://com.webos.service.networkinput/getPointerInputSocket");
    assert (Webos.Commands.POWER_STATE == "ssap://com.webos.service.tvpower/power/getPowerState");
    assert (Webos.Commands.NETWORK_INFO == "ssap://com.webos.service.connectionmanager/getinfo");
    assert (Webos.Commands.LAUNCH_APP == "ssap://system.launcher/launch");
    assert (Webos.Commands.LIVE_TV_APP == "com.webos.app.livetv");

    assert (Webos.Wol.is_mac ("AA:BB:CC:DD:EE:0f"));
    assert (!Webos.Wol.is_mac ("00:00:00:00:00:00"));

    var packet = Webos.Wol.magic_packet ("AA:bb:CC:DD:EE:0f");
    assert (packet.length == 102);
    assert (packet[0] == 0xff && packet[5] == 0xff);
    assert (packet[6] == 0xaa && packet[7] == 0xbb && packet[101] == 0x0f);

    var dial = "HTTP/1.1 200 OK\r\nWAKEUP: MAC=aa:bb:cc:dd:ee:ff;Timeout=60\r\n\r\n";
    assert (Webos.Discovery.wake_mac (dial) == "aa:bb:cc:dd:ee:ff");
    assert (Webos.Discovery.wake_mac ("HTTP/1.1 200 OK\r\n\r\n") == "");

    assert (Webos.Discovery.extract_tag ("<n>Ana &amp; Leo</n>", "n") == "Ana & Leo");
    assert (Webos.Discovery.extract_tag ("<n>&amp;lt;</n>", "n") == "&lt;");
}
