// Lock -- the session lock (ext-session-lock-v1): Super+L, the idle
// daemon and `loginctl lock-session` all arrive as `xcy shell ipc lock`.
// One PAM conversation (/etc/pam.d/xcyos-lock) serves every screen.
// If the shell dies while locked, the compositor keeps the screens
// covered (the protocol's guarantee); `xcy shell ipc lock` then falls
// back to hyprlock.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.services

Scope {
    id: root

    // what the user typed, handed to PAM when it asks
    property string pending: ""
    property string message: ""
    property bool busy: pam.active

    function submit(password: string): void {
        if (password === "" || pam.active)
            return;
        root.pending = password;
        root.message = "";
        pam.start();
    }

    PamContext {
        id: pam

        config: "xcyos-lock"
        onPamMessage: {
            if (pam.responseRequired) {
                pam.respond(root.pending);
                root.pending = "";
            } else if (pam.message !== "") {
                root.message = pam.message;
            }
        }
        onCompleted: result => {
            root.pending = "";
            if (result === PamResult.Success) {
                root.message = "";
                Shell.locked = false;
            } else {
                root.message = "Wrong password";
            }
        }
        onError: err => root.message = "Cannot check the password"
    }

    WlSessionLock {
        id: lock

        locked: Shell.locked

        WlSessionLockSurface {
            color: Theme.background

            LockSurface {
                anchors.fill: parent
                lock: root
            }
        }
    }
}
