pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The notification server (org.freedesktop.Notifications) and history.
// Only one server can own that name: stop mako / dunst / swaync / another
// shell's notifications first, or grimshell can't receive any.
//
// entries: newest first, plain objects (they outlive the D-Bus notification):
//   { key, id, app, appIcon, summary, body, image, urgency, time, actions:[{id,text}], live }
// `live` is the Notification while the app can still act on it (actions, close).
// History (no live parts) is kept in $XDG_CACHE_HOME/grimshell/notifications.json.
//
// Lua: notifications = { timeout = 5000, timeout_low = 3000, timeout_critical = 0,
//        max_popups = 4, dnd_critical = true, history = 100, position = "top-right" }
// IPC: grimshell ipc notifications toggle | clear | dnd [on|off|toggle] | count
Singleton {
    id: root

    readonly property var cfg: Config.data.notifications ?? ({})
    readonly property bool dnd: Shell.flag("dnd")
    property var entries: []
    property var popups: [] // keys shown as popups, oldest first
    property int unread: 0
    property int nextKey: 1

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        actionIconsSupported: false
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: false
        imageSupported: true
        persistenceSupported: true
        onNotification: n => root.add(n)
    }

    function urgencyName(u): string {
        return u === NotificationUrgency.Critical ? "critical" : u === NotificationUrgency.Low ? "low" : "normal";
    }

    function snapshot(n, key: int): var {
        return {
            key: key,
            id: n.id,
            app: n.appName || "",
            appIcon: n.appIcon || n.desktopEntry || "",
            summary: n.summary || "",
            body: n.body || "",
            image: n.image || "",
            urgency: urgencyName(n.urgency),
            time: Date.now(),
            transient: n.transient,
            resident: n.resident,
            timeout: n.expireTimeout,
            actions: (n.actions ?? []).map(a => ({ id: a.identifier, text: a.text })),
            live: n
        };
    }

    function add(n) {
        n.tracked = true;
        // replaces_id: the same object comes back updated
        const old = entries.find(e => e.live === n);
        const e = snapshot(n, old ? old.key : nextKey++);
        entries = [e].concat(entries.filter(x => x !== old)).slice(0, Math.max(20, cfg.history ?? 100));
        n.closed.connect(reason => root.closed(e.key, reason));
        if (!old)
            unread++;
        showPopup(e);
        save.restart();
        Config.emit("notification", { app: e.app, summary: e.summary, body: e.body, urgency: e.urgency });
    }

    function closed(key: int, reason) {
        // the app withdrew it (e.g. message read elsewhere): drop it entirely
        if (reason === NotificationCloseReason.CloseRequested)
            entries = entries.filter(e => e.key !== key);
        else
            entries = entries.map(e => e.key === key ? Object.assign({}, e, { live: null, actions: [] }) : e);
        hidePopup(key);
        save.restart();
    }

    // ---------------------------------------------------------------- popups
    function timeoutFor(e): int {
        if (e.urgency === "critical")
            return cfg.timeout_critical ?? 0; // 0 = stays until dismissed
        if (e.timeout > 0)
            return e.timeout;
        return e.urgency === "low" ? (cfg.timeout_low ?? 3000) : (cfg.timeout ?? 5000);
    }
    function showPopup(e) {
        if (dnd && !(e.urgency === "critical" && (cfg.dnd_critical ?? true)))
            return;
        if (Shell.open === "notifications")
            return; // the center is open: it's already in view
        const max = cfg.max_popups ?? 4;
        popups = popups.filter(k => k !== e.key).concat([e.key]).slice(-max);
    }
    function hidePopup(key: int) {
        if (popups.includes(key))
            popups = popups.filter(k => k !== key);
    }
    function entry(key: int): var {
        return entries.find(e => e.key === key) ?? null;
    }

    // ---------------------------------------------------------------- actions
    // default click: the "default" action if the app has one
    function activate(e) {
        const def = e.actions.find(a => a.id === "default");
        if (def)
            invoke(e, def.id);
        else
            hidePopup(e.key);
    }
    function invoke(e, actionId: string) {
        const a = (e.live?.actions ?? []).find(x => x.identifier === actionId);
        if (a)
            a.invoke(); // the server closes it unless the notification is resident
        hidePopup(e.key);
        if (!e.resident)
            remove(e);
        Shell.close();
    }
    function remove(e) {
        e.live?.dismiss();
        entries = entries.filter(x => x.key !== e.key);
        hidePopup(e.key);
        save.restart();
    }
    function removeApp(app: string) {
        for (const e of entries.filter(x => x.app === app))
            e.live?.dismiss();
        entries = entries.filter(x => x.app !== app);
        popups = popups.filter(k => entries.some(e => e.key === k));
        save.restart();
    }
    function clear() {
        for (const e of entries)
            e.live?.dismiss();
        entries = [];
        popups = [];
        save.restart();
    }
    function markRead() {
        unread = 0;
    }

    // newest first, grouped by app: [{ app, appIcon, items: [...] }]
    readonly property var groups: {
        const out = [], at = {};
        for (const e of entries) {
            const k = e.app || e.appIcon || "?";
            if (at[k] === undefined) {
                at[k] = out.length;
                out.push({ app: e.app, appIcon: e.appIcon, items: [] });
            }
            out[at[k]].items.push(e);
        }
        return out;
    }

    // "now", "5m", "2h", "yesterday", "3 Dec"
    function ago(t: real, now: real): string {
        const s = Math.max(0, (now - t) / 1000);
        if (s < 60)
            return "now";
        if (s < 3600)
            return `${Math.floor(s / 60)}m`;
        const d = new Date(t), today = new Date(now);
        if (d.toDateString() === today.toDateString())
            return `${Math.floor(s / 3600)}h`;
        const y = new Date(now - 86400000);
        if (d.toDateString() === y.toDateString())
            return "yesterday";
        return d.toLocaleDateString(Qt.locale(), "d MMM");
    }
    // a ticking "now" for ago(); minutes are enough
    property real now: Date.now()
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.now = Date.now()
    }

    // ---------------------------------------------------------------- history file
    FileView {
        id: store
        path: Config.cacheDir + "/notifications.json"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try {
            const old = JSON.parse(store.text()) ?? [];
            // after a restart the apps can't be reached any more: no actions;
            // generated images (image://…) are gone too
            const restored = old.map(e => Object.assign({}, e, {
                    key: nextKey++,
                    live: null,
                    actions: [],
                    image: /^(\/|file:)/.test(e.image ?? "") ? e.image : ""
                }));
            // keep anything that arrived while loading (live ones survive reloads)
            entries = entries.concat(restored.filter(r => !entries.some(e => e.id === r.id && e.time === r.time)));
        } catch (err) {}
    }
    Timer {
        id: save
        interval: 1500
        onTriggered: store.setText(JSON.stringify(root.entries.filter(e => !e.transient).map(e => Object.assign({}, e, { live: undefined, actions: undefined }))))
    }

    // the center being open counts as reading them
    Connections {
        target: Shell
        function onOpenChanged() {
            if (Shell.open === "notifications") {
                root.popups = [];
                root.markRead();
            }
        }
    }

    IpcHandler {
        target: "notifications"

        function toggle(): void {
            Shell.toggle("notifications");
        }
        function clear(): void {
            root.clear();
        }
        // on | off | toggle
        function dnd(mode: string): void {
            Shell.setFlag("dnd", mode === "on" ? true : mode === "off" ? false : !root.dnd);
        }
        function count(): int {
            return root.entries.length;
        }
    }
}
