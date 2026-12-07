pragma Singleton

import QtQuick
import Quickshell

// Spotlight logic. Apps are matched here (desktop entries); files and
// content come from the grimshell daemon (fff). Lua:
//   spotlight = {
//     roots = { "~" },                 -- indexed folders (hidden dirs skipped, .gitignore/.ignore respected)
//     max_results = 50,
//     open = { apps = "default", files = "default", content = "default" },
//       -- "default" = the default app (xdg-open); or an argv list with
//       -- {path} {line} {dir} placeholders, e.g. { "kitty", "hx", "{path}:{line}" }
//   }
Singleton {
    id: root

    readonly property var cfg: Config.data.spotlight ?? ({})
    readonly property var categories: ["all", "apps", "files", "content"]

    property string query: ""
    property string category: "all"
    property var files: []
    property var content: []
    property bool indexing: false
    property bool pending: false // waiting for the daemon
    property int requestId: 0

    // ---------------------------------------------------------------- apps
    readonly property var allApps: (DesktopEntries.applications?.values ?? []).filter(a => !a.noDisplay)
    readonly property var launches: Config.state.app_launches ?? ({})

    // 0 = no match; higher = better
    function scoreText(text: string, q: string): real {
        if (!text)
            return 0;
        const t = text.toLowerCase();
        if (t === q)
            return 100;
        if (t.startsWith(q))
            return 80;
        const i = t.indexOf(q);
        if (i > 0 && /[\s\-_.]/.test(t[i - 1]))
            return 65;
        if (i >= 0)
            return 45;
        // in-order subsequence: only word initials ("lo w" → LibreOffice Writer)
        // or a tight cluster, so "niri" doesn't match "NVIDIA X Server Settings"
        let j = 0, first = -1, last = -1, initials = true;
        for (let k = 0; k < t.length && j < q.length; k++) {
            if (t[k] === q[j]) {
                if (first < 0)
                    first = k;
                last = k;
                if (k > 0 && !/[\s\-_.]/.test(t[k - 1]))
                    initials = false;
                j++;
            }
        }
        if (j < q.length)
            return 0;
        return initials ? 30 : (last - first + 1) <= q.length + 2 ? 12 : 0;
    }
    function scoreApp(a, q: string): real {
        const s = Math.max(scoreText(a.name, q), scoreText(a.genericName, q) * 0.7, ...(a.keywords ?? []).map(k => scoreText(k, q) * 0.6), scoreText((a.command ?? [])[0]?.split("/").pop() ?? "", q) * 0.6);
        return s > 0 ? s + Math.min(20, (launches[a.id] ?? 0) * 2) : 0;
    }
    readonly property var apps: {
        const q = query.trim().toLowerCase();
        if (q === "")
            return allApps.slice().sort((a, b) => (launches[b.id] ?? 0) - (launches[a.id] ?? 0) || a.name.localeCompare(b.name));
        return allApps.map(a => ({
                    a: a,
                    s: scoreApp(a, q)
                })).filter(x => x.s > 0).sort((x, y) => y.s - x.s || x.a.name.localeCompare(y.a.name)).map(x => x.a);
    }

    // ---------------------------------------------------------------- daemon
    function refresh() {
        const q = query.trim();
        const cats = category === "all" ? ["files", "content"] : category === "apps" ? [] : [category];
        if (q === "" || cats.length === 0) {
            files = [];
            content = [];
            pending = false;
            return;
        }
        requestId++;
        pending = true;
        Config.send({
            type: "search",
            id: requestId,
            query: q,
            categories: cats,
            limit: cfg.max_results ?? 50,
            typos: cfg.typos ?? false
        });
    }
    onQueryChanged: refresh()
    onCategoryChanged: refresh()

    Connections {
        target: Config
        function onSearchResults(msg) {
            if (msg.id !== root.requestId)
                return;
            root.files = msg.files ?? [];
            root.content = msg.content ?? [];
            root.indexing = msg.indexing ?? false;
            root.pending = false;
        }
    }

    // ---------------------------------------------------------------- rows
    // Flat list for the view: headers (in "all") + result rows.
    // row: { kind: "header"|"app"|"file"|"content", … }
    readonly property var rows: {
        const out = [];
        const all = category === "all";
        const q = query.trim();
        const add = (kind, label, list, max) => {
            if (list.length === 0)
                return;
            if (all)
                out.push({
                    kind: "header",
                    label: label,
                    count: list.length
                });
            for (const x of list.slice(0, max))
                out.push(kind === "app" ? {
                    kind: "app",
                    entry: x
                } : Object.assign({
                    kind: kind
                }, x));
        };
        if (all || category === "apps")
            add("app", "Apps", apps, all ? (q === "" ? 8 : 6) : 200);
        if (all || category === "files")
            add("file", "Files", files, all ? 8 : 200);
        if (all || category === "content")
            add("content", "Content", content, all ? 8 : 200);
        return out;
    }

    // ---------------------------------------------------------------- open
    function launch(row, alt: bool) {
        if (row.kind === "app") {
            row.entry.execute();
            Config.setState("app_launches", Object.assign({}, launches, {
                [row.entry.id]: (launches[row.entry.id] ?? 0) + 1
            }));
            return;
        }
        const path = row.path;
        const dir = path.slice(0, path.lastIndexOf("/")) || "/";
        // alt (Shift+Enter): reveal the folder instead
        if (alt) {
            Quickshell.execDetached(["xdg-open", dir]);
            return;
        }
        const how = (cfg.open ?? {})[row.kind === "file" ? "files" : "content"] ?? "default";
        if (Array.isArray(how) && how.length > 0)
            Quickshell.execDetached(how.map(a => String(a).replace("{path}", path).replace("{line}", row.line ?? 1).replace("{dir}", dir)));
        else
            openDefault(path, dir);
    }

    // Open with the default app. gio knows when nothing is registered for the
    // file's type (and follows type inheritance, e.g. text/x-python ->
    // text/plain); then a notification says so and offers the folder instead
    // of failing silently. Other gio errors fall back to xdg-open.
    function openDefault(path: string, dir: string) {
        Quickshell.execDetached(["sh", "-c", `
f="$1"; d="$2"
err=$(gio open "$f" 2>&1) && exit 0
case "$err" in
  *"default application"*|*"No application"*|*"no application"*|*"not supported"*)
    type=$(gio info -a standard::content-type "$f" 2>/dev/null | sed -n 's/.*standard::content-type: //p')
    act=$(notify-send -a grimshell -i dialog-question -A folder="Show in folder" \
      "No app to open $(basename "$f")" \
      "Nothing is set to open \${type:-this kind of file}. Pick one with your file manager's 'Open with', or: xdg-mime default APP.desktop \${type:-TYPE}")
    [ "$act" = folder ] && xdg-open "$d" ;;
  *) xdg-open "$f" ;;
esac`, "grimshell-open", path, dir]);
    }

    // category the next open starts in (the launcher bar item sets "apps")
    property string nextCategory: ""
    function reset() {
        query = "";
        category = nextCategory || (cfg.default_category ?? "all");
        nextCategory = "";
        files = [];
        content = [];
    }
}
