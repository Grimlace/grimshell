pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

// Window looks for niri, from the theme: gaps, corner radius, border, focus
// ring, shadow. grimshell writes them to a small KDL file (niri.file) that your
// niri config includes once, at the end:
//     include "grimshell.kdl"
// niri reloads it by itself, so a theme / matugen / dark-light change recolours
// the borders at once. Colours are theme roles ("primary", "outlineVariant" …)
// or "#rrggbb[aa]".
// Lua: niri = { enabled, file, gaps, radius, border = { … }, focus_ring = { … }, shadow = { … } }
Singleton {
    id: root

    readonly property var cfg: Config.data.niri ?? ({})
    readonly property bool enabled: Config.ready && cfg.enabled !== false
    readonly property string home: Quickshell.env("HOME") ?? ""
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string file: {
        // GRIMSHELL_NIRI_FILE wins (the test harness points it at a temp file)
        const f = Quickshell.env("GRIMSHELL_NIRI_FILE") || (cfg.file ?? "~/.config/niri/grimshell.kdl");
        return f.startsWith("~/") ? home + f.slice(1) : f;
    }

    // a theme role / token or a literal colour -> "#rrggbbaa"
    function hex(ref, alpha): string {
        const s = String(ref ?? "");
        const c = s.startsWith("#") ? Qt.color(s) : Theme.resolve(s);
        const two = v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0");
        return "#" + two(c.r) + two(c.g) + two(c.b) + two(c.a * (alpha ?? 1));
    }
    function colors(o, fallback): string {
        const lines = [];
        const grad = o.gradient; // second colour: a gradient from active to it
        if (grad)
            lines.push(`active-gradient from="${hex(o.active ?? fallback.active)}" to="${hex(grad)}" angle=${o.angle ?? 45}`);
        else
            lines.push(`active-color "${hex(o.active ?? fallback.active)}"`);
        lines.push(`inactive-color "${hex(o.inactive ?? fallback.inactive)}"`);
        lines.push(`urgent-color "${hex(o.urgent ?? fallback.urgent)}"`);
        return lines.map(l => "        " + l).join("\n");
    }

    readonly property string text: {
        if (!enabled)
            return "";
        // depend on the theme so colours follow it
        const _ = [Theme.dark, Theme.primary, Theme.outline, Theme.error];
        const b = cfg.border ?? {}, f = cfg.focus_ring ?? {}, s = cfg.shadow ?? {};
        const roles = { active: "primary", inactive: "outlineVariant", urgent: "error" };
        const out = ["// Written by grimshell from your theme (settings: niri = { … }).", "// Changes here are overwritten; change them in grimshell's settings.", "", "layout {"];
        if (cfg.gaps !== undefined)
            out.push(`    gaps ${cfg.gaps}`);
        out.push("    border {", `        ${b.enabled === false ? "off" : "on"}`, `        width ${b.width ?? 2}`, colors(b, roles), "    }");
        out.push("    focus-ring {", `        ${f.enabled === true ? "on" : "off"}`, `        width ${f.width ?? 2}`, colors(f, roles), "    }");
        out.push("    shadow {", `        ${s.enabled === false ? "off" : "on"}`, `        softness ${s.softness ?? 30}`, `        spread ${s.spread ?? 5}`, `        offset x=0 y=${s.offset ?? 5}`, `        color "${hex(s.color ?? "shadow", s.opacity ?? 0.45)}"`, "    }");
        out.push("    tab-indicator {", colors({}, roles), "    }");
        out.push("    insert-hint {", `        color "${hex("primary", 0.35)}"`, "    }");
        out.push("}", "");
        if (cfg.radius !== undefined)
            out.push("window-rule {", `    geometry-corner-radius ${cfg.radius}`, "    clip-to-geometry true", "}", "");
        return out.join("\n");
    }

    // write only when it changes (niri reloads on every write)
    property string written: ""
    onTextChanged: if (enabled && text !== "")
        Qt.callLater(write)
    onEnabledChanged: if (enabled)
        Qt.callLater(write)
    function write() {
        if (!enabled || text === "" || text === written || !view.loadedOnce)
            return;
        if (view.text() === text) {
            written = text;
            return;
        }
        written = text;
        view.setText(text);
    }

    FileView {
        id: view
        property bool loadedOnce: false
        path: root.enabled ? root.file : ""
        printErrors: false
        onLoaded: {
            loadedOnce = true;
            root.write();
        }
        onLoadFailed: {
            loadedOnce = true; // not there yet: create it
            root.write();
        }
    }

    IpcHandler {
        target: "niri"

        // the KDL grimshell writes, e.g. to check it
        function show(): string {
            return root.text;
        }
        function write(): void {
            root.written = "";
            root.write();
        }
    }
}
