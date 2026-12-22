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
    assert (Webos.Commands.LAUNCH_APP == "ssap://system.launcher/launch");
    assert (Webos.Commands.LIVE_TV_APP == "com.webos.app.livetv");
}
