// shell.qml -- the xcyOS graphical greeter (ADR-X30), an option beside
// tuigreet: greetd runs `xcy greeter run -- tuigreet …`, which starts
// `cage -s -- qs -p /usr/share/xcyos/greeter` and becomes tuigreet when
// this cannot start (no 3D, missing pieces, two failed starts).
//
// Everything it shows comes from `xcy greeter info --json`: the users,
// the session entries of the four desktops, the keyboard layout of
// /etc/xcyos/keyboard.conf (cage already runs with it) and the system
// palette (`xcy theme set --system`). The login goes through
// Quickshell.Services.Greetd. The layout of a centred card with the last
// user and session remembered follows quickshell-d77's greeter
// (behaviour only, no code: its licence is not stated).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    // the palette: cobalt-night until xcy answers
    property color accent: "#58a6ff"
    property color ink: "#e6edf3"
    property color paper: "#0d1117"
    property color faint: "#8b949e"
    property color edge: "#30363d"
    property color alarm: "#f85149"

    property var users: []
    property var sessions: []
    property string keyboardLayout: "us"
    property int userIndex: 0
    property int sessionIndex: 0
    property string note: ""
    property bool busy: false
    property string secret: ""

    readonly property string userName: root.users.length > 0 ? root.users[root.userIndex].name : ""
    readonly property var session: root.sessions.length > 0 ? root.sessions[root.sessionIndex] : null

    function load(text: string): void {
        let d;
        try {
            d = JSON.parse(text);
        } catch (e) {
            root.note = "xcy greeter info did not answer";
            return;
        }
        if (d.v !== 1)
            return;
        root.users = d.users;
        root.sessions = d.sessions;
        root.keyboardLayout = d.layout;
        const c = d.colors ?? {};
        root.accent = c.accent ?? root.accent;
        root.ink = c.foreground ?? root.ink;
        root.paper = c.background ?? root.paper;
        root.faint = c.muted ?? root.faint;
        root.edge = c.border ?? root.edge;
        root.alarm = c.error ?? root.alarm;
        const u = root.users.findIndex(x => x.name === d.last_user);
        root.userIndex = Math.max(0, u);
        const s = root.sessions.findIndex(x => x.name === d.last_session);
        root.sessionIndex = Math.max(0, s);
    }

    function cycleUser(d: int): void {
        const n = root.users.length;
        if (n > 0)
            root.userIndex = (root.userIndex + d + n) % n;
    }

    function cycleSession(d: int): void {
        const n = root.sessions.length;
        if (n > 0)
            root.sessionIndex = (root.sessionIndex + d + n) % n;
    }

    function login(password: string): void {
        if (root.busy || root.userName === "" || !root.session)
            return;
        root.busy = true;
        root.note = "";
        root.secret = password;
        Greetd.createSession(root.userName);
    }

    function fail(text: string): void {
        root.busy = false;
        root.secret = "";
        root.note = text;
        if (Greetd.state !== GreetdState.Inactive)
            Greetd.cancelSession();
    }

    Connections {
        target: Greetd

        function onAuthMessage(message: string, error: bool, responseRequired: bool, echoResponse: bool): void {
            if (responseRequired && !echoResponse && root.secret !== "") {
                Greetd.respond(root.secret);
                root.secret = "";
            } else if (responseRequired) {
                // a second question (a one-time code, a new password):
                // the text greeter asks those
                root.fail(message + " (use the text login screen for this)");
            } else if (message !== "") {
                root.note = message;
            }
        }
        function onAuthFailure(message: string): void {
            root.fail(message !== "" ? message : "Wrong password");
        }
        function onReadyToLaunch(): void {
            Quickshell.execDetached(["xcy", "greeter", "remember", root.userName, root.session.name]);
            Greetd.launch(root.session.exec, [], true);
        }
        function onError(error: string): void {
            root.fail(error);
        }
    }

    Process {
        command: ["xcy", "greeter", "info", "--json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.load(this.text)
        }
    }

    FloatingWindow {
        color: root.paper

        LoginCard {
            anchors.fill: parent
            greeter: root
        }
    }

    // `xcy greeter run` waits for this; without it in 30 s it shows tuigreet
    Component.onCompleted: {
        console.info("xcyos-greeter: ready");
        Quickshell.execDetached(["xcy", "greeter", "ready"]);
    }
}
