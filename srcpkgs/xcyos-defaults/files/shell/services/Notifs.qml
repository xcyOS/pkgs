// Notifs -- the notification server (org.freedesktop.Notifications; it
// replaces dunst), the popups on screen, the history and Do Not Disturb.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    // the notifications currently shown as popups, newest first
    property var popups: []
    // Do Not Disturb: popups stay away (critical ones still show); the
    // history keeps everything
    property bool dnd: false
    readonly property var history: server.trackedNotifications.values
    readonly property int count: root.history.length

    function drop(n: Notification): void {
        root.popups = root.popups.filter(p => p !== n);
    }

    function clearAll(): void {
        for (const n of Array.from(root.history))
            n.dismiss();
        root.popups = [];
    }

    // how long a popup stays: the sender's timeout, else 6 s; a critical
    // one stays until it is dismissed
    function lifetime(n: Notification): int {
        if (n.urgency === NotificationUrgency.Critical)
            return 0;
        return n.expireTimeout > 0 ? Math.round(n.expireTimeout * 1000) : 6000;
    }

    NotificationServer {
        id: server

        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: false
        imageSupported: true
        persistenceSupported: true
        // ADR-X26: a reply typed under the notification (chat apps)
        inlineReplySupported: true

        onNotification: n => {
            n.tracked = true;
            n.closed.connect(() => root.drop(n));
            if (root.dnd && n.urgency !== NotificationUrgency.Critical)
                return;
            if (n.transient && root.dnd)
                return;
            root.popups = [n].concat(root.popups).slice(0, 5);
        }
    }
}
