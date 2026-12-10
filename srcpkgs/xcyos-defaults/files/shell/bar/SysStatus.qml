// SysStatus -- the system at a glance, all from `xcy shell watch`: a
// recording, updates, media, network, Bluetooth, night light, keep
// awake, power profile, brightness, volume, battery. The wheel changes volume and
// brightness through `xcy shell key` (the same path as the media keys, so
// the OSD appears); network, Bluetooth and volume open their popover
// (panels/), the others their settings page.
import QtQuick
import qs.services
import qs.widgets

Row {
    spacing: 4

    Pill {
        visible: !Sys.online
        warn: true
        label: "xcy offline"
    }
    Pill {
        // `xcy capture record`: a click stops it
        visible: Sys.recording !== null
        warn: true
        label: "REC"
        onClicked: Sys.run(["xcy", "capture", "record", "stop"])
    }
    Pill {
        visible: Sys.updates > 0
        accent: true
        label: Sys.updates + " updates"
        onClicked: Shell.openSettings("Updates")
    }
    Pill {
        // left: the media popover; middle: play or pause; wheel: next/prev
        visible: Sys.media !== null && (Sys.media.status === "Playing" || Sys.media.status === "Paused")
        label: Sys.media ? (Sys.media.status === "Paused" ? "|| " : "") + (Sys.media.artist ? Sys.media.artist + " - " : "") + Sys.media.title : ""
        width: Math.min(implicitWidth, 260)
        onClicked: button => button === Qt.MiddleButton ? Sys.run(["xcy", "shell", "key", "play"]) : Shell.togglePanel("media")
        onScrolled: delta => Sys.run(["xcy", "shell", "key", delta > 0 ? "next" : "prev"])
    }
    Pill {
        visible: Sys.online
        label: Sys.network ? (Sys.network.type === "wifi" ? "Wi-Fi " + Sys.network.name : "Wired") : "Offline"
        warn: Sys.network === null
        onClicked: button => button === Qt.RightButton ? Shell.openSettings("Network") : Shell.togglePanel("wifi")
    }
    Pill {
        visible: Sys.bluetooth !== null
        label: Sys.bluetooth ? "BT on" : "BT off"
        onClicked: button => button === Qt.RightButton ? Shell.openSettings("Bluetooth") : Shell.togglePanel("bt")
    }
    Pill {
        // `xcy nightlight`: a click turns it on or off, right click: settings
        visible: Sys.nightlight !== null && Sys.nightlight.active === true
        label: "Night"
        onClicked: button => button === Qt.RightButton ? Shell.openSettings("Night light") : Sys.run(["xcy", "nightlight", "toggle"])
    }
    Pill {
        // `xcy power inhibit` (Super+Alt+I): shown while on; a click turns
        // it off, right click: the Power page
        visible: Sys.idleInhibit
        accent: true
        label: "Awake"
        onClicked: button => button === Qt.RightButton ? Shell.openSettings("Power") : Sys.run(["xcy", "power", "inhibit", "off"])
    }
    Pill {
        visible: Sys.powerProfile !== ""
        label: Sys.powerProfile === "performance" ? "Perf" : (Sys.powerProfile === "power-saver" ? "Saver" : "Balanced")
        onClicked: Shell.openSettings("Power")
    }
    Pill {
        visible: Sys.brightness !== null
        label: "Light " + Sys.brightness + "%"
        onScrolled: delta => Sys.run(["xcy", "shell", "key", delta > 0 ? "brightness-up" : "brightness-down"])
        onClicked: Shell.openSettings("Displays")
    }
    Pill {
        // left: the audio popover; middle: mute; wheel: volume
        visible: Sys.volume !== null
        label: Sys.volume ? (Sys.volume.muted ? "Muted" : "Vol " + Sys.volume.percent + "%") : ""
        onClicked: button => button === Qt.MiddleButton ? Sys.run(["xcy", "shell", "key", "mute"]) : Shell.togglePanel("audio")
        onScrolled: delta => Sys.run(["xcy", "shell", "key", delta > 0 ? "volume-up" : "volume-down"])
    }
    Pill {
        // the charge limit of `xcy power charge-limit` shows as "max N"
        // (battery.charge_limit, null without one); the alerts come from
        // `xcy shell watch` itself (xcy power alerts)
        id: batteryPill

        readonly property var limit: Sys.battery ? (Sys.battery.charge_limit ?? null) : null

        visible: Sys.battery !== null
        label: Sys.battery ? (Sys.battery.status === "Charging" ? "+" : "") + Sys.battery.percent + "%" + (batteryPill.limit !== null ? " max " + batteryPill.limit : "") : ""
        warn: Sys.battery !== null && Sys.battery.percent <= 15 && Sys.battery.status !== "Charging"
        onClicked: Shell.openSettings("Power")
    }
}
