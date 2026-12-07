pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// niri state via its IPC socket: one connection for the event stream, one for
// actions (niri accepts many requests per connection).
Singleton {
    id: root

    readonly property string socketPath: Quickshell.env("NIRI_SOCKET") ?? ""
    readonly property bool available: socketPath !== ""

    // [{ id, idx, name, output, is_active, is_focused, is_urgent, active_window_id }]
    property var workspaces: []
    // id -> { id, title, app_id, pid, workspace_id, is_focused, is_floating, is_urgent, layout }
    property var windows: ({})
    property var focusedWindowId: null
    property bool overviewOpen: false
    // keyboard layouts (xkb names, e.g. "English (US)") and the active one
    property var layouts: []
    property int layoutIndex: 0
    readonly property string layout: layouts[layoutIndex] ?? ""

    readonly property var focusedWindow: focusedWindowId !== null ? (windows[focusedWindowId] ?? null) : null
    readonly property var focusedWorkspace: workspaces.find(w => w.is_focused) ?? null

    function workspacesOn(output: string): var {
        return workspaces.filter(w => w.output === output).sort((a, b) => a.idx - b.idx);
    }

    // Windows of a workspace in visual order: columns left→right, tiles top→bottom, floating last.
    function windowsIn(workspaceId: int): var {
        const pos = w => w.layout?.pos_in_scrolling_layout ?? [1e6, 1e6];
        return Object.values(windows).filter(w => w.workspace_id === workspaceId).sort((a, b) => {
            const pa = pos(a), pb = pos(b);
            return pa[0] - pb[0] || pa[1] - pb[1] || a.id - b.id;
        });
    }

    // ---- actions
    function action(act) {
        if (!actions.connected)
            return;
        actions.write(JSON.stringify({ Action: act }) + "\n");
        actions.flush();
    }
    function focusWorkspace(id: int) {
        action({ FocusWorkspace: { reference: { Id: id } } });
    }
    function focusWorkspaceRelative(delta: int) {
        action(delta > 0 ? { FocusWorkspaceDown: {} } : { FocusWorkspaceUp: {} });
    }
    // next / previous workspace on one monitor (the bar's), not the focused one
    function focusWorkspaceOn(output: string, delta: int) {
        const list = workspacesOn(output);
        if (list.length === 0)
            return focusWorkspaceRelative(delta);
        const i = list.findIndex(w => w.is_active);
        const t = list[Math.max(0, Math.min(list.length - 1, i + delta))];
        if (t && (t.id !== list[i]?.id || !list[i]?.is_focused))
            focusWorkspace(t.id);
    }
    function switchLayout(next: bool) {
        action({ SwitchLayout: { layout: next ? "Next" : "Prev" } });
    }
    function focusWindow(id: int) {
        action({ FocusWindow: { id: id } });
    }
    function closeWindow(id: int) {
        action({ CloseWindow: { id: id } });
    }
    function quit() {
        action({ Quit: { skip_confirmation: true } });
    }

    // ---- event stream
    function handle(line: string) {
        let ev;
        try {
            ev = JSON.parse(line);
        } catch (e) {
            return;
        }
        const [kind, d] = Object.entries(ev)[0] ?? [];
        switch (kind) {
        case "WorkspacesChanged":
            workspaces = d.workspaces;
            break;
        case "KeyboardLayoutsChanged":
            layouts = d.keyboard_layouts?.names ?? [];
            layoutIndex = d.keyboard_layouts?.current_idx ?? 0;
            break;
        case "KeyboardLayoutSwitched":
            layoutIndex = d.idx ?? 0;
            break;
        case "WorkspaceActivated":
            {
                const target = workspaces.find(w => w.id === d.id);
                if (!target)
                    break;
                workspaces = workspaces.map(w => {
                    const out = Object.assign({}, w);
                    if (w.output === target.output)
                        out.is_active = w.id === d.id;
                    if (d.focused)
                        out.is_focused = w.id === d.id;
                    return out;
                });
                break;
            }
        case "WorkspaceActiveWindowChanged":
            workspaces = workspaces.map(w => w.id === d.workspace_id ? Object.assign({}, w, { active_window_id: d.active_window_id }) : w);
            break;
        case "WorkspaceUrgencyChanged":
            workspaces = workspaces.map(w => w.id === d.id ? Object.assign({}, w, { is_urgent: d.urgent }) : w);
            break;
        case "WindowsChanged":
            {
                const map = {};
                for (const w of d.windows)
                    map[w.id] = w;
                windows = map;
                focusedWindowId = d.windows.find(w => w.is_focused)?.id ?? null;
                break;
            }
        case "WindowOpenedOrChanged":
            {
                const map = Object.assign({}, windows);
                if (d.window.is_focused) {
                    for (const id in map)
                        if (map[id].is_focused)
                            map[id] = Object.assign({}, map[id], { is_focused: false });
                    focusedWindowId = d.window.id;
                }
                map[d.window.id] = d.window;
                windows = map;
                break;
            }
        case "WindowClosed":
            {
                const map = Object.assign({}, windows);
                delete map[d.id];
                windows = map;
                if (focusedWindowId === d.id)
                    focusedWindowId = null;
                break;
            }
        case "WindowFocusChanged":
            {
                const map = {};
                for (const id in windows)
                    map[id] = Object.assign({}, windows[id], { is_focused: windows[id].id === d.id });
                windows = map;
                focusedWindowId = d.id;
                break;
            }
        case "WindowUrgencyChanged":
            if (windows[d.id]) {
                const map = Object.assign({}, windows);
                map[d.id] = Object.assign({}, map[d.id], { is_urgent: d.urgent });
                windows = map;
            }
            break;
        case "WindowLayoutsChanged":
            {
                const map = Object.assign({}, windows);
                for (const [id, layout] of d.changes)
                    if (map[id])
                        map[id] = Object.assign({}, map[id], { layout: layout });
                windows = map;
                break;
            }
        case "OverviewOpenedOrClosed":
            overviewOpen = d.is_open;
            break;
        }
    }

    // Forward to Lua hooks (qs.on("window_focus" / "workspace", ...)).
    onFocusedWindowIdChanged: {
        const w = focusedWindow;
        Config.emit("window_focus", w ? { id: w.id, app_id: w.app_id, title: w.title, workspace_id: w.workspace_id } : null);
    }
    onFocusedWorkspaceChanged: {
        const ws = focusedWorkspace;
        if (ws)
            Config.emit("workspace", { id: ws.id, idx: ws.idx, name: ws.name, output: ws.output });
    }

    Socket {
        id: events
        path: root.socketPath
        connected: root.available
        onConnectedChanged: {
            if (connected) {
                write('"EventStream"\n');
                flush();
            } else if (root.available) {
                reconnect.start();
            }
        }
        parser: SplitParser {
            onRead: line => root.handle(line)
        }
    }

    Socket {
        id: actions
        path: root.socketPath
        connected: root.available
        onConnectedChanged: if (!connected && root.available)
            reconnect.start()
        parser: SplitParser {
            onRead: line => {
                if (line.includes('"Err"'))
                    console.warn("[niri] action failed:", line);
            }
        }
    }

    Timer {
        id: reconnect
        interval: 1000
        onTriggered: {
            events.connected = true;
            actions.connected = true;
        }
    }
}
