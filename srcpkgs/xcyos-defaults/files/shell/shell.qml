// shell.qml -- the xcyOS desktop shell (Quickshell frontend, ADR-X20)
//
// Started by every compositor as `xcy shell launch COMPOSITOR`, which
// becomes `qs -n -p /usr/share/xcyos/shell`. Everything it shows comes
// from `xcy` (docs/SHELL-PROTOCOL.md); every key reaches it through
// `xcy shell ipc VERB`, which calls the IpcHandler below.
//
// Layout: services/ (singletons: data and UI state), widgets/ (small
// shared pieces), bar/, launcher/, notifications/, lock/, osd/, panels/
// (bar popovers, clipboard, keys, polkit, the power menu), settings/.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.bar
import qs.launcher
import qs.notifications
import qs.lock
import qs.osd
import qs.panels
import qs.settings

ShellRoot {
    // one bar per screen
    Variants {
        model: Quickshell.screens

        Bar {}
    }

    Launcher {}
    Popups {}
    History {}
    Lock {}
    OsdWindow {}
    Popover {}
    Clipboard {}
    KeysOverlay {}
    PowerMenu {}
    Switcher {}

    // the polkit password prompt: built from its file at start, so a
    // Quickshell without its Polkit module loses only this, and the
    // classic agent takes over (`xcy shell polkit-agent --classic`)
    Scope {
        id: polkit

        Component.onCompleted: {
            const c = Qt.createComponent("panels/PolkitDialog.qml");
            if (c.status === Component.Ready && c.createObject(polkit) !== null)
                return;
            console.warn("polkit prompt unavailable: " + c.errorString());
            Sys.run(["xcy", "shell", "polkit-agent", "--classic"]);
        }
    }

    // the settings window exists only while open: closing it (the
    // compositor's close) destroys it, and the next open builds it anew
    LazyLoader {
        active: Shell.settingsOpen

        SettingsWindow {}
    }

    // `xcy shell ipc VERB` lands here (qs ipc -p /usr/share/xcyos/shell
    // call shell VERB); the verbs are the ones `xcy shell ipc` accepts
    IpcHandler {
        target: "shell"

        function launcher(): void {
            Shell.launcherOpen = !Shell.launcherOpen;
        }
        function lock(): void {
            Shell.locked = true;
        }
        function settings(): void {
            Shell.openSettings("");
        }
        function notifications(): void {
            Shell.historyOpen = !Shell.historyOpen;
        }
        function osd(kind: string, value: int): void {
            Osd.show(kind, value);
        }
        function clipboard(): void {
            Shell.clipboardOpen = !Shell.clipboardOpen;
        }
        function keys(): void {
            Shell.keysOpen = !Shell.keysOpen;
        }
        function power(): void {
            Shell.powerOpen = !Shell.powerOpen;
        }
        function page(name: string): void {
            Shell.openSettings(name);
        }
        // ADR-X30: Alt+Tab, Alt+Shift+Tab
        function switcher(dir: string): void {
            Shell.switcherStep(dir === "prev" ? "prev" : "next");
        }
        function panel(name: string): void {
            Shell.togglePanel(name === "bluetooth" ? "bt" : name);
        }
    }
}
