// Shell -- the shell's own UI state: which surface is open.
pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool launcherOpen: false
    property bool historyOpen: false
    property bool settingsOpen: false
    property bool locked: false
    // the settings page to show when the window opens ("" = keep)
    property string settingsPage: ""
    // the bar popover that is open: "wifi", "bt", "audio", "calendar",
    // "media" or ""
    property string panel: ""
    // the clipboard history (Super+V) and the key overlay (Super+/)
    property bool clipboardOpen: false
    property bool keysOpen: false
    // the power menu (Super+Shift+Escape, ADR-X26)
    property bool powerOpen: false
    // the window switcher (Alt+Tab, ADR-X30); switcherStep carries
    // each xcy shell ipc switcher next|prev to it
    property bool switcherOpen: false

    signal switcherStep(string dir)

    function openSettings(page: string): void {
        if (page !== "")
            root.settingsPage = page;
        root.launcherOpen = false;
        root.panel = "";
        root.settingsOpen = true;
    }

    // a second click on the same bar item closes its popover
    function togglePanel(name: string): void {
        root.panel = root.panel === name ? "" : name;
    }

    // locking closes every other surface first
    onLockedChanged: {
        if (root.locked) {
            root.launcherOpen = false;
            root.historyOpen = false;
            root.panel = "";
            root.clipboardOpen = false;
            root.keysOpen = false;
            root.powerOpen = false;
            root.switcherOpen = false;
        }
    }
}
