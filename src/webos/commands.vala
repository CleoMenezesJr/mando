namespace Webos {
    /**
     * SSAP endpoints used by the app.
     * Reference: verified against LG 49NANO80VNA / webOS 5.0 by the
     * lg-webos-laptop-remote project (MIT), and the lgtv2 library.
     */
    namespace Commands {
        public const string VOLUME_UP = "ssap://audio/volumeUp";
        public const string VOLUME_DOWN = "ssap://audio/volumeDown";
        public const string SET_VOLUME = "ssap://audio/setVolume";
        public const string GET_VOLUME = "ssap://audio/getVolume";
        public const string SET_MUTE = "ssap://audio/setMute";

        public const string CHANNEL_UP = "ssap://tv/channelUp";
        public const string CHANNEL_DOWN = "ssap://tv/channelDown";
        public const string CURRENT_CHANNEL = "ssap://tv/getCurrentChannel";

        public const string EXTERNAL_INPUTS = "ssap://tv/getExternalInputList";
        public const string SWITCH_INPUT = "ssap://tv/switchInput";

        public const string MEDIA_PLAY = "ssap://media.controls/play";
        public const string MEDIA_PAUSE = "ssap://media.controls/pause";
        public const string MEDIA_STOP = "ssap://media.controls/stop";
        public const string MEDIA_REWIND = "ssap://media.controls/rewind";
        public const string MEDIA_FAST_FORWARD = "ssap://media.controls/fastForward";

        public const string POWER_OFF = "ssap://system/turnOff";

        public const string LIVE_TV_APP = "com.webos.app.livetv";
        public const string LAUNCH_APP = "ssap://system.launcher/launch";
        public const string LIST_APPS = "ssap://com.webos.applicationManager/listLaunchPoints";
        public const string FOREGROUND_APP = "ssap://com.webos.applicationManager/getForegroundAppInfo";

        public const string SEND_TEXT = "ssap://com.webos.service.ime/insertText";
        public const string SEND_ENTER = "ssap://com.webos.service.ime/sendEnterKey";
        public const string DELETE_CHARS = "ssap://com.webos.service.ime/deleteCharacters";

        public const string POINTER_SOCKET = "ssap://com.webos.service.networkinput/getPointerInputSocket";
    }
}
