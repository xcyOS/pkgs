// PolkitDialog -- the password prompt of polkit, drawn by the shell in
// its own colours (Quickshell.Services.Polkit; Void builds Quickshell
// with polkit). shell.qml loads this file through a Loader, so a build
// without the module only loses this file: the shell then starts the
// classic agent (`xcy shell polkit-agent --classic`). The password goes
// straight to the agent (AuthFlow.submit), never to a command line.
import QtQuick
import Quickshell
import Quickshell.Services.Polkit
import Quickshell.Wayland
import qs.services
import qs.widgets

Scope {
    id: root

    PolkitAgent {
        id: agent
    }

    // not registered after a while (another agent owns the session):
    // hand over to the classic one, which reports why
    Timer {
        interval: 5000
        running: true
        onTriggered: {
            if (!agent.isRegistered)
                Sys.run(["xcy", "shell", "polkit-agent", "--classic"]);
        }
    }

    PanelWindow {
        id: win

        readonly property var flow: agent.flow

        visible: agent.isActive && win.flow !== null
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: Theme.scrim
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "xcyos-polkit"

        onVisibleChanged: pw.text = ""

        Rectangle {
            anchors.centerIn: parent
            width: 440
            height: body.implicitHeight + 2 * Theme.pad * 1.5
            radius: Theme.radius
            color: Theme.background
            border.width: Theme.hairline
            border.color: Theme.border

            Column {
                id: body

                anchors.fill: parent
                anchors.margins: Theme.pad * 1.5
                spacing: Theme.gap

                Txt {
                    font.pixelSize: Theme.textLarge
                    font.bold: true
                    text: "Authentication required"
                }
                Txt {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: win.flow ? win.flow.message : ""
                }
                Txt {
                    width: parent.width
                    dim: true
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.textSmall
                    text: win.flow ? win.flow.actionId : ""
                }
                Field {
                    id: pw

                    width: parent.width
                    focus: true
                    secret: win.flow ? !win.flow.responseVisible : true
                    placeholder: win.flow && win.flow.inputPrompt ? win.flow.inputPrompt : "Password"
                    onAccepted: win.flow.submit(pw.text)
                    Keys.onEscapePressed: win.flow.cancelAuthenticationRequest()
                }
                Txt {
                    width: parent.width
                    visible: win.flow !== null && (win.flow.failed || win.flow.supplementaryMessage !== "")
                    wrapMode: Text.Wrap
                    color: win.flow && win.flow.supplementaryIsError ? Theme.error : Theme.warning
                    text: win.flow ? (win.flow.supplementaryMessage || "That did not work. Try again.") : ""
                }
                Row {
                    spacing: Theme.gap

                    Btn {
                        primary: true
                        label: "Authenticate"
                        onClicked: win.flow.submit(pw.text)
                    }
                    Btn {
                        label: "Cancel"
                        onClicked: win.flow.cancelAuthenticationRequest()
                    }
                }
            }
        }
    }
}
