pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// The design system. Components only use what is here:
//   colour roles (Theme.text, Theme.primary …) and tokens derived from them
//   (Theme.hover, Theme.glass …), metrics, motion and fonts.
// Nothing references a concrete colour, so palettes / light-dark variants /
// matugen swap everything. Config (Lua `theme = { … }`):
//   palette = "catppuccin-mocha", light_palette = "catppuccin-latte"  (theme files),
//   mode = "dark" | "light" | "auto", sync_system = true (set GTK/GNOME scheme too),
//   colors = { primary = "blue", hover = "#ffffff10", … }  -- override any role/token
//   font = "X" (one font for everything) or fonts = { ui, mono, clock }
//   icons = "mono" | "color", radius = { sm, md, lg }, motion = { speed, fast, normal, slow, spring }
//   look = { bar, panels, cards, islands, lock, borders, shadows, glow, dim }  -- 0..1
Singleton {
    id: root

    readonly property var cfg: Config.theme

    // ---------------------------------------------------------------- scheme
    // Themes are JSON files with Material 3 role names (what matugen emits);
    // grimshell resolves `palette` (dark) and `light_palette` and sends both.
    // Mode: runtime toggle (state.json) wins over the config's theme.mode.
    property bool systemPrefersDark: true
    readonly property string mode: Config.state.theme_mode ?? cfg.mode ?? "dark"
    readonly property bool wantDark: mode === "auto" ? systemPrefersDark : mode !== "light"
    readonly property var scheme: (wantDark ? Config.themes.dark : Config.themes.light) ?? Config.themes.dark ?? null
    readonly property var m3: scheme?.colors ?? ({})
    readonly property var swatches: scheme?.palette ?? ({})
    readonly property bool dark: scheme ? scheme.mode !== "light" : sys.window.hslLightness < 0.5
    readonly property string schemeName: scheme?.name ?? "system"
    readonly property var overrides: cfg.colors ?? {}

    // Until grimshell answers, use the system Qt palette (no hardcoded colours).
    SystemPalette {
        id: sys
        colorGroup: SystemPalette.Active
    }

    // Our role -> [Material 3 key, …fallbacks]. A fallback starting with "@"
    // is another of our roles; "sys:x" is the system palette.
    readonly property var roleMap: ({
            background: ["background", "surface", "sys:window"],
            backgroundAlt: ["surface_container_low", "surface_dim", "@background"],
            backgroundDeep: ["surface_container_lowest", "@backgroundAlt"],
            surface: ["surface_container", "surface_variant", "sys:base"],
            surfaceHigh: ["surface_container_high", "@surface"],
            surfaceHighest: ["surface_container_highest", "@surfaceHigh"],
            outline: ["outline", "sys:mid"],
            outlineVariant: ["outline_variant", "@outline"],
            text: ["on_surface", "on_background", "sys:windowText"],
            textDim: ["on_surface_variant", "@text"],
            textMuted: ["on_surface_muted", "@outline"],
            textFaint: ["on_surface_faint", "@outline"],
            primary: ["primary", "sys:highlight"],
            onPrimary: ["on_primary", "sys:highlightedText"],
            secondary: ["secondary", "@primary"],
            tertiary: ["tertiary", "@secondary"],
            error: ["error", "@primary"],
            warning: ["warning", "@tertiary"],
            success: ["success", "@secondary"],
            info: ["info", "@primary"],
            shadow: ["shadow", "@backgroundDeep"]
        })

    // Resolve a colour reference: Lua override → our role → Material 3 key →
    // palette swatch (e.g. "teal") → literal colour string.
    function resolve(ref: string): color {
        return resolveIn(ref, 0);
    }
    function resolveIn(ref, depth) {
        if (!ref || depth > 8)
            return "transparent";
        if (ref.startsWith("@"))
            return resolveIn(ref.slice(1), depth + 1);
        if (ref.startsWith("sys:"))
            return sys[ref.slice(4)];
        const o = overrides[ref];
        if (o !== undefined && o !== ref)
            return resolveIn(o, depth + 1);
        const chain = roleMap[ref];
        if (chain) {
            for (const k of chain) {
                if (k.startsWith("@") || k.startsWith("sys:"))
                    return resolveIn(k, depth + 1);
                if (m3[k])
                    return m3[k];
            }
        }
        if (m3[ref])
            return m3[ref];
        if (swatches[ref])
            return swatches[ref];
        return ref;
    }
    // A role, unless Lua overrides the derived token `name` directly.
    function token(name: string, derived: color): color {
        return overrides[name] !== undefined ? resolve(overrides[name]) : derived;
    }

    // ---------------------------------------------------------------- roles
    readonly property color background: resolve("background")
    readonly property color backgroundAlt: resolve("backgroundAlt")
    readonly property color backgroundDeep: resolve("backgroundDeep")
    readonly property color surface: resolve("surface")
    readonly property color surfaceHigh: resolve("surfaceHigh")
    readonly property color surfaceHighest: resolve("surfaceHighest")
    readonly property color outline: resolve("outline")
    readonly property color outlineVariant: resolve("outlineVariant")
    readonly property color text: resolve("text")
    readonly property color textDim: resolve("textDim")
    readonly property color textMuted: resolve("textMuted")
    readonly property color textFaint: resolve("textFaint")
    readonly property color primary: resolve("primary")
    readonly property color onPrimary: resolve("onPrimary")
    readonly property color secondary: resolve("secondary")
    readonly property color tertiary: resolve("tertiary")
    readonly property color error: resolve("error")
    readonly property color warning: resolve("warning")
    readonly property color success: resolve("success")
    readonly property color info: resolve("info")
    readonly property color shadow: resolve("shadow")

    // ---------------------------------------------------------------- look
    // theme.look: opacities and strengths, 0..1 (or 0..100 as a percentage).
    readonly property var look: cfg.look ?? ({})
    function frac(key: string, fallback: real): real {
        let v = look[key];
        if (typeof v !== "number")
            return fallback;
        if (v > 1)
            v /= 100;
        return Math.max(0, Math.min(1, v));
    }
    readonly property real barOpacity: frac("bar", 0.86)
    readonly property real panelOpacity: frac("panels", 0.95)
    readonly property real cardOpacity: frac("cards", dark ? 0.55 : 0.7)
    readonly property real islandOpacity: frac("islands", 0.75)
    readonly property real lockOpacity: frac("lock", 0.72)
    readonly property real borderStrength: frac("borders", 1)
    readonly property real shadowStrength: frac("shadows", 1)
    readonly property real glowStrength: frac("glow", 1)
    readonly property real dimStrength: frac("dim", 0.3)

    // ---------------------------------------------------------------- derived tokens
    // Surfaces
    // The bar can have its own colours, apart from the palette / matugen:
    // bar.background / bar.foreground = a role or "#rrggbb" (nil = the theme's)
    readonly property color barBase: Config.bar.background ? resolve(String(Config.bar.background)) : backgroundAlt
    readonly property color barText: Config.bar.foreground ? resolve(String(Config.bar.foreground)) : text
    readonly property color barInk: Config.bar.foreground ? Qt.alpha(barText, 0.82) : ink
    readonly property color barHover: Qt.alpha(barText, 0.08)
    readonly property color glass: token("glass", Qt.alpha(barBase, barOpacity))        // bar
    readonly property color popup: token("popup", Qt.alpha(backgroundAlt, panelOpacity))        // panels, menus
    readonly property color card: token("card", Qt.alpha(surface, cardOpacity))  // grouped blocks inside panels
    // control center sections: a small step up from the panel (part of the way
    // to the surface colour, faintly tinted with the accent), so blocks read
    // as their own without jumping out, whatever the palette's spacing
    readonly property color section: token("section", Qt.alpha(Qt.tint(Qt.tint(backgroundAlt, Qt.alpha(surfaceHigh, 0.4)), Qt.alpha(primary, 0.04)), Math.min(1, panelOpacity)))
    readonly property color sectionBorder: token("sectionBorder", Qt.alpha(Qt.tint(resolve("outlineVariant"), Qt.alpha(primary, 0.12)), 0.4 * borderStrength))
    readonly property color island: token("island", Qt.alpha(surface, islandOpacity))           // bar item capsules
    readonly property color islandHover: token("islandHover", Qt.alpha(surfaceHigh, Math.min(1, islandOpacity + 0.1)))
    // Lines
    readonly property color line: token("line", Qt.alpha(outline, 0.32 * borderStrength))                // hairlines / dividers
    readonly property color frame: token("frame", Qt.alpha(surface, borderStrength))                              // section frames
    readonly property color frameStrong: token("frameStrong", Qt.alpha(surfaceHigh, borderStrength))
    readonly property color popupBorder: token("popupBorder", Qt.alpha(textMuted, 0.22 * borderStrength))
    // Interaction (text-tinted, so they lighten on dark and darken on light themes)
    readonly property color hover: token("hover", Qt.alpha(text, 0.06))
    readonly property color pressed: token("pressed", Qt.alpha(text, 0.1))
    readonly property color selected: token("selected", Qt.alpha(text, 0.08))
    // Accent
    readonly property color accentSoft: token("accentSoft", Qt.alpha(primary, 0.16))
    readonly property color accentLine: token("accentLine", Qt.alpha(primary, 0.5))
    readonly property color accentGlow: token("accentGlow", Qt.alpha(primary, (dark ? 0.55 : 0.35) * glowStrength))
    // Controls
    readonly property color track: token("track", surfaceHigh)
    readonly property color trackFill: token("trackFill", textDim)
    readonly property color knob: token("knob", text)
    // Icon ink: monochrome icons use this
    readonly property color ink: token("ink", textDim)
    readonly property color shadowColor: Qt.alpha(shadow, (dark ? 0.6 : 0.25) * shadowStrength)
    // behind centred popups (spotlight, power menu)
    readonly property color scrim: token("scrim", Qt.alpha(shadow, (dark ? 1 : 0.5) * dimStrength))
    // floating controls over the wallpaper (lock screen)
    readonly property color veil: token("veil", Qt.alpha(backgroundAlt, lockOpacity))
    readonly property color veilHover: token("veilHover", Qt.alpha(backgroundAlt, Math.min(1, lockOpacity + 0.18)))

    // ---------------------------------------------------------------- icons
    readonly property bool monoIcons: (cfg.icons ?? "mono") === "mono"

    // ---------------------------------------------------------------- fonts
    // theme.font = "X" sets every role; theme.fonts = { ui, mono, clock } per role.
    readonly property string fontUi: cfg.font ?? cfg.fonts?.ui ?? "Inter"
    readonly property string fontMono: cfg.font ?? cfg.fonts?.mono ?? "JetBrains Mono"
    readonly property string fontClock: cfg.font ?? cfg.fonts?.clock ?? fontMono
    readonly property string iconFont: cfg.icon_font ?? "Material Symbols Rounded"
    readonly property real fontSize: cfg.font_size ?? 13
    readonly property real fontSizeSmall: fontSize - 1.5
    readonly property real fontSizeTiny: fontSize - 3
    readonly property real iconSize: cfg.icon_size ?? 16
    // the bar can have its own sizes: bar.font_size / bar.icon_size (nil = the ones above)
    readonly property real barFontSize: Config.bar.font_size ?? fontSize
    readonly property real barIconSize: Config.bar.icon_size ?? iconSize
    // A font role name ("ui" | "mono" | "clock") or a family name -> family.
    function font(ref: string): string {
        return ({ ui: fontUi, mono: fontMono, clock: fontClock })[ref] ?? ref;
    }

    // ---------------------------------------------------------------- metrics
    readonly property real radiusSm: cfg.radius?.sm ?? 7
    readonly property real radiusMd: cfg.radius?.md ?? 12
    readonly property real radiusLg: cfg.radius?.lg ?? 16
    readonly property real pad: 8

    // ---------------------------------------------------------------- motion
    readonly property real speed: cfg.motion?.speed ?? 1
    readonly property bool spring: cfg.motion?.spring ?? true
    readonly property int durFast: (cfg.motion?.fast ?? 90) * speed
    readonly property int durNormal: (cfg.motion?.normal ?? 160) * speed
    readonly property int durSlow: (cfg.motion?.slow ?? 260) * speed
    // Springy curve for things that move/grow; plain curve for fades/colours.
    readonly property int springEasing: spring ? Easing.OutBack : Easing.OutCubic
    readonly property real springOvershoot: 1.25
    readonly property int easing: Easing.OutCubic

    // ---------------------------------------------------------------- light / dark
    // setMode("dark" | "light" | "auto"): saved in state.json; with
    // theme.sync_system (default true) also sets the system colour scheme so
    // GTK/libadwaita/portal-aware apps follow. Lua hook: qs.on("theme_mode", fn).
    function setMode(m: string) {
        if (!["dark", "light", "auto"].includes(m))
            return;
        Config.setState("theme_mode", m);
        if (cfg.sync_system !== false && m !== "auto")
            Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", m === "light" ? "prefer-light" : "prefer-dark"]);
        Config.emit("theme_mode", { mode: m, dark: m === "auto" ? systemPrefersDark : m !== "light" });
    }
    function toggleMode() {
        setMode(dark ? "light" : "dark");
    }

    // qs ipc call theme toggle | set light | get
    IpcHandler {
        target: "theme"

        function toggle(): void {
            root.toggleMode();
        }
        function set(mode: string): void {
            root.setMode(mode);
        }
        function get(): string {
            return `${root.mode} (${root.schemeName})`;
        }
    }

    // Follow the system colour scheme when mode = "auto".
    function parseScheme(line: string) {
        if (line.includes("prefer-dark"))
            systemPrefersDark = true;
        else if (line.includes("prefer-light") || line.includes("default"))
            systemPrefersDark = false;
    }
    Process {
        running: root.mode === "auto"
        command: ["gsettings", "get", "org.gnome.desktop.interface", "color-scheme"]
        stdout: SplitParser {
            onRead: line => root.parseScheme(line)
        }
    }
    Process {
        running: root.mode === "auto"
        command: ["gsettings", "monitor", "org.gnome.desktop.interface", "color-scheme"]
        stdout: SplitParser {
            onRead: line => root.parseScheme(line)
        }
    }
}
