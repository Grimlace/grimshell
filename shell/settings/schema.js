.pragma library

// Everything the settings GUI shows, by page. Field types:
//   toggle · choice {options} · slider {min,max,step,percent,unit} ·
//   number {min,max,step,unit,nullable,nullLabel} · text {placeholder,mono} ·
//   strftime · font · color · path {folder} · order {options} (pick + order) ·
//   set {options} (pick, fixed order) · strings {placeholder, numbers} ·
//   keys {options} (one key per action) · outputs (a path per monitor) ·
//   colorref {roles, nullable} (a theme role or #hex) · baritems
// Options: ["a", "b"] or [{ key, label }]. Paths are dotted config paths.

// idle timeouts, minutes (0 = never)
const idleTimes = [1, 2, 3, 5, 10, 15, 20, 30, 45, 60, 120].map(m => ({ key: m, label: m < 60 ? `${m} min` : `${m / 60} h` })).concat([{ key: 0, label: "Never" }]);

const fonts = [
    { key: "ui", label: "UI font" }, { key: "mono", label: "Mono font" }, { key: "clock", label: "Clock font" }
];
const powerActions = [
    { key: "lock", label: "Lock" }, { key: "suspend", label: "Suspend" }, { key: "hibernate", label: "Hibernate" },
    { key: "logout", label: "Log out" }, { key: "reboot", label: "Restart" }, { key: "poweroff", label: "Shut down" }
];
const ccSections = [
    { key: "wifi", label: "Wi-Fi" }, { key: "bluetooth", label: "Bluetooth" }, { key: "sound", label: "Sound" },
    { key: "displays", label: "Displays" }, { key: "clipboard", label: "Clipboard" }
];

var pages = [
    {
        id: "theme", label: "Theme", icon: "palette",
        sections: [
            {
                title: "Colours",
                fields: [
                    { path: "theme.source", label: "Colour source", type: "choice", options: [{ key: "palette", label: "Palette" }, { key: "matugen", label: "Matugen" }],
                      help: "A fixed palette, or Material You colours generated from the wallpaper (needs matugen)" },
                    { path: "theme.mode", label: "Mode", type: "choice", options: [{ key: "dark", label: "Dark" }, { key: "light", label: "Light" }, { key: "auto", label: "Auto" }],
                      help: "Auto follows the system colour scheme. The quick toggle saves its own choice, which wins over this" },
                    { path: "theme.palette", label: "Dark palette", type: "choice", options: "themes", when: "theme.source=palette" },
                    { path: "theme.light_palette", label: "Light palette", type: "choice", options: "themes", when: "theme.source=palette" },
                    { path: "theme.sync_system", label: "Set the GTK / GNOME colour scheme too", type: "toggle" },
                    { path: "theme.icons", label: "App icons", type: "choice", options: [{ key: "mono", label: "Tinted" }, { key: "color", label: "Colour" }] }
                ]
            },
            {
                title: "Matugen", when: "theme.source=matugen",
                fields: [
                    { path: "theme.matugen.scheme", label: "Scheme", type: "choice",
                      options: ["tonal-spot", "content", "expressive", "fidelity", "fruit-salad", "monochrome", "neutral", "rainbow", "vibrant"] },
                    { path: "theme.matugen.contrast", label: "Contrast", type: "slider", min: -1, max: 1, step: 0.1 },
                    { path: "theme.matugen.pick", label: "Seed from the image's", type: "choice",
                      options: [{ key: "saturation", label: "Most saturated" }, { key: "less-saturation", label: "Least saturated" },
                                { key: "darkness", label: "Darkest" }, { key: "lightness", label: "Lightest" }, { key: "value", label: "Brightest" }] },
                    { path: "theme.matugen.color", label: "Seed colour", type: "color", placeholder: "from the image",
                      help: "A colour here wins over the image" },
                    { path: "theme.matugen.image", label: "Image", type: "path", placeholder: "the current wallpaper" },
                    { path: "theme.matugen.semantic.warning", label: "Warning colour", type: "color", help: "Blended into the scheme" },
                    { path: "theme.matugen.semantic.success", label: "Success colour", type: "color" },
                    { path: "theme.matugen.semantic.info", label: "Info colour", type: "color" }
                ]
            }
        ]
    },
    {
        id: "style", label: "Style", icon: "opacity",
        sections: [
            {
                title: "Transparency",
                fields: [
                    { path: "theme.look.bar", label: "Bar", type: "slider", min: 0, max: 1, step: 0.01, percent: true, fallback: 0.86 },
                    { path: "theme.look.panels", label: "Panels and menus", type: "slider", min: 0, max: 1, step: 0.01, percent: true, fallback: 0.95 },
                    { path: "theme.look.cards", label: "Cards inside panels", type: "slider", min: 0, max: 1, step: 0.01, percent: true, fallback: 0.55 },
                    { path: "theme.look.islands", label: "Bar item capsules", type: "slider", min: 0, max: 1, step: 0.01, percent: true, fallback: 0.75, help: "Turn the capsules on in Bar → Items: Islands" },
                    { path: "theme.look.lock", label: "Lock screen controls", type: "slider", min: 0, max: 1, step: 0.01, percent: true, fallback: 0.72 }
                ]
            },
            {
                title: "Depth",
                fields: [
                    { path: "theme.look.borders", label: "Borders and dividers", type: "slider", min: 0, max: 1, step: 0.01, percent: true, fallback: 1 },
                    { path: "theme.look.shadows", label: "Shadows", type: "slider", min: 0, max: 1, step: 0.01, percent: true, fallback: 1 },
                    { path: "theme.look.glow", label: "Accent glow", type: "slider", min: 0, max: 1, step: 0.01, percent: true, fallback: 1 },
                    { path: "theme.look.dim", label: "Dim behind spotlight / power menu", type: "slider", min: 0, max: 1, step: 0.01, percent: true, fallback: 0.3 }
                ]
            },
            {
                title: "Corners",
                fields: [
                    { path: "theme.radius.sm", label: "Small (buttons, rows)", type: "slider", min: 0, max: 24, step: 1, unit: "px" },
                    { path: "theme.radius.md", label: "Medium (cards)", type: "slider", min: 0, max: 32, step: 1, unit: "px" },
                    { path: "theme.radius.lg", label: "Large (panels)", type: "slider", min: 0, max: 40, step: 1, unit: "px" }
                ]
            },
            {
                title: "Motion",
                fields: [
                    { path: "theme.motion.speed", label: "Animation length", type: "slider", min: 0, max: 3, step: 0.05, unit: "×",
                      help: "0 turns animations off, 2 makes them twice as slow" },
                    { path: "theme.motion.spring", label: "Springy movement", type: "toggle" },
                    { path: "theme.motion.fast", label: "Fast (hover, colours)", type: "number", min: 0, max: 1000, step: 10, unit: "ms" },
                    { path: "theme.motion.normal", label: "Normal (fades)", type: "number", min: 0, max: 1000, step: 10, unit: "ms" },
                    { path: "theme.motion.slow", label: "Slow (panels sliding)", type: "number", min: 0, max: 2000, step: 10, unit: "ms" }
                ]
            }
        ]
    },
    {
        id: "fonts", label: "Fonts", icon: "match_case",
        sections: [
            {
                title: "Fonts",
                fields: [
                    { path: "theme.fonts.ui", label: "Interface", type: "font" },
                    { path: "theme.fonts.mono", label: "Monospace", type: "font" },
                    { path: "theme.fonts.clock", label: "Clock", type: "font" },
                    { path: "theme.font_size", label: "Text size", type: "slider", min: 9, max: 20, step: 0.5, unit: "px" }
                ]
            },
            {
                title: "Icons",
                fields: [
                    { path: "theme.icon_font", label: "Icon font", type: "font" },
                    { path: "theme.icon_size", label: "Icon size", type: "slider", min: 10, max: 28, step: 1, unit: "px" }
                ]
            }
        ]
    },
    {
        id: "windows", label: "Windows", icon: "select_window",
        sections: [
            {
                title: "Windows in niri",
                fields: [
                    { path: "niri.enabled", label: "Style niri's windows", type: "toggle",
                      help: "Writes ~/.config/niri/grimshell.kdl. Add include \"grimshell.kdl\" at the end of your niri config" },
                    { path: "niri.gaps", label: "Space between windows", type: "number", min: 0, max: 64, step: 1, unit: "px", nullable: true, nullLabel: "niri", when: "niri.enabled=true" },
                    { path: "niri.radius", label: "Corner radius", type: "number", min: 0, max: 40, step: 1, unit: "px", nullable: true, nullLabel: "niri", when: "niri.enabled=true" },
                    { path: "niri.file", label: "File", type: "path", placeholder: "~/.config/niri/grimshell.kdl", when: "niri.enabled=true" }
                ]
            },
            {
                title: "Border",
                when: "niri.enabled=true",
                fields: [
                    { path: "niri.border.enabled", label: "Border", type: "toggle", help: "Colours follow the theme, matugen included" },
                    { path: "niri.border.width", label: "Width", type: "slider", min: 1, max: 12, step: 1, unit: "px", when: "niri.border.enabled=true" },
                    { path: "niri.border.active", label: "Focused window", type: "colorref", when: "niri.border.enabled=true" },
                    { path: "niri.border.gradient", label: "Fade into", type: "colorref", nullable: true, nullLabel: "No gradient", when: "niri.border.enabled=true" },
                    { path: "niri.border.angle", label: "Gradient angle", type: "slider", min: 0, max: 360, step: 15, unit: "°", when: "niri.border.enabled=true" },
                    { path: "niri.border.inactive", label: "Other windows", type: "colorref", when: "niri.border.enabled=true" },
                    { path: "niri.border.urgent", label: "Wants attention", type: "colorref", when: "niri.border.enabled=true" }
                ]
            },
            {
                title: "Focus ring",
                when: "niri.enabled=true",
                fields: [
                    { path: "niri.focus_ring.enabled", label: "Focus ring", type: "toggle", help: "Drawn outside the border; most people use one or the other" },
                    { path: "niri.focus_ring.width", label: "Width", type: "slider", min: 1, max: 12, step: 1, unit: "px", when: "niri.focus_ring.enabled=true" },
                    { path: "niri.focus_ring.active", label: "Focused window", type: "colorref", when: "niri.focus_ring.enabled=true" },
                    { path: "niri.focus_ring.inactive", label: "Other windows", type: "colorref", when: "niri.focus_ring.enabled=true" },
                    { path: "niri.focus_ring.urgent", label: "Wants attention", type: "colorref", when: "niri.focus_ring.enabled=true" }
                ]
            },
            {
                title: "Shadow",
                when: "niri.enabled=true",
                fields: [
                    { path: "niri.shadow.enabled", label: "Shadow", type: "toggle" },
                    { path: "niri.shadow.color", label: "Colour", type: "colorref", roles: ["shadow", "backgroundDeep", "primary", "outline"], when: "niri.shadow.enabled=true" },
                    { path: "niri.shadow.opacity", label: "Strength", type: "slider", min: 0, max: 1, step: 0.01, percent: true, when: "niri.shadow.enabled=true" },
                    { path: "niri.shadow.softness", label: "Softness", type: "slider", min: 0, max: 100, step: 1, unit: "px", when: "niri.shadow.enabled=true" },
                    { path: "niri.shadow.spread", label: "Spread", type: "slider", min: 0, max: 40, step: 1, unit: "px", when: "niri.shadow.enabled=true" },
                    { path: "niri.shadow.offset", label: "Drop", type: "slider", min: 0, max: 40, step: 1, unit: "px", when: "niri.shadow.enabled=true" }
                ]
            }
        ]
    },
    {
        id: "bar", label: "Bar", icon: "toolbar",
        sections: [
            {
                title: "Items",
                fields: [{ path: "bar", label: "Items", type: "baritems" }]
            },
            {
                title: "Shape",
                fields: [
                    { path: "bar.position", label: "Position", type: "choice", options: [{ key: "top", label: "Top" }, { key: "bottom", label: "Bottom" }] },
                    { path: "bar.items_style", label: "Items", type: "choice", options: [{ key: "plain", label: "Plain" }, { key: "islands", label: "Islands" }],
                      help: "Islands gives every item its own capsule" },
                    { path: "bar.height", label: "Height", type: "slider", min: 22, max: 60, step: 1, unit: "px" },
                    { path: "bar.margin", label: "Gap to the screen edges", type: "slider", min: 0, max: 32, step: 1, unit: "px" },
                    { path: "bar.radius", label: "Corner radius", type: "slider", min: 0, max: 30, step: 1, unit: "px" },
                    { path: "bar.padding", label: "Inner padding", type: "slider", min: 0, max: 40, step: 1, unit: "px" },
                    { path: "bar.spacing", label: "Space between items", type: "slider", min: 0, max: 24, step: 1, unit: "px" },
                    { path: "bar.border", label: "Hairline on the inner edge", type: "toggle" },
                    { path: "bar.scroll", label: "Wheel on empty bar space", type: "choice",
                      options: [{ key: "workspaces", label: "Workspaces" }, { key: "volume", label: "Volume" }, { key: "none", label: "Nothing" }],
                      help: "Workspaces switches on the monitor the bar is on" }
                ]
            },
            {
                title: "Colours",
                fields: [
                    { path: "bar.background", label: "Bar colour", type: "colorref", nullable: true, nullLabel: "Theme", help: "Its own colour, apart from the palette / matugen. Transparency stays in Style → Bar" },
                    { path: "bar.foreground", label: "Icons and text", type: "colorref", nullable: true, nullLabel: "Theme", help: "Pick one that reads well on the bar colour" }
                ]
            },
            {
                title: "Text and icons",
                fields: [
                    { path: "bar.font_size", label: "Text size", type: "number", min: 8, max: 24, step: 0.5, unit: "px", nullable: true, nullLabel: "theme",
                      help: "Empty: the theme's text size" },
                    { path: "bar.icon_size", label: "Icon size", type: "number", min: 10, max: 32, step: 1, unit: "px", nullable: true, nullLabel: "theme",
                      help: "Empty: the theme's icon size. Tray icons follow it too" }
                ]
            }
        ]
    },
    {
        id: "widgets", label: "Bar widgets", icon: "widgets",
        sections: [
            {
                title: "Status (network · bluetooth · volume · battery)",
                fields: [
                    { path: "status.mode", label: "Buttons", type: "choice", options: [{ key: "mesh", label: "One, opens the control center" }, { key: "split", label: "One each, opens just its own" }],
                      help: "Split: clicking Wi-Fi shows only the networks, and so on. Right click any of them for the full control center" }
                ]
            },
            {
                title: "Clock",
                fields: [
                    { path: "clock.format", label: "Format", type: "strftime" },
                    { path: "clock.tooltip_format", label: "Tooltip format", type: "strftime" },
                    { path: "clock.font", label: "Font", type: "choice", options: fonts },
                    { path: "clock.locale", label: "Locale", type: "text", placeholder: "your language (LANG)", mono: true,
                      help: "For day and month names, e.g. es_CO or en_GB" }
                ]
            },
            {
                title: "Workspaces",
                fields: [
                    { path: "workspaces.show_empty", label: "Show empty workspaces", type: "toggle" },
                    { path: "workspaces.hover_preview", label: "List windows on hover", type: "toggle" },
                    { path: "workspaces.dot_size", label: "Dot size", type: "slider", min: 4, max: 16, step: 1, unit: "px" },
                    { path: "workspaces.active_width", label: "Active workspace width", type: "slider", min: 8, max: 48, step: 1, unit: "px" }
                ]
            },
            {
                title: "Window title",
                fields: [
                    { path: "window_title.max_width", label: "Maximum width", type: "slider", min: 100, max: 800, step: 10, unit: "px" },
                    { path: "window_title.show_icon", label: "App icon", type: "toggle" }
                ]
            },
            {
                title: "Tray",
                fields: [{ path: "tray.icon_size", label: "Icon size", type: "number", min: 10, max: 32, step: 1, unit: "px", nullable: true, nullLabel: "bar" },
                    { path: "tray.native_menu", label: "Use the app's own menus", type: "toggle", help: "Off: menus in grimshell's style" }]
            },
            {
                title: "Weather",
                fields: [
                    { path: "weather.enabled", label: "Weather", type: "toggle", help: "From Open-Meteo (free, no account). Bar item: weather" },
                    { path: "weather.location", label: "Location", type: "text", placeholder: "from your IP address",
                      help: "A city, e.g. Santo Domingo or Madrid, Spain" },
                    { path: "weather.units", label: "Units", type: "choice", options: [{ key: "metric", label: "°C, km/h" }, { key: "imperial", label: "°F, mph" }] },
                    { path: "weather.interval", label: "Update every", type: "number", min: 5, max: 360, step: 5, unit: "min" }
                ]
            },
            {
                title: "Clipboard",
                fields: [
                    { path: "clipboard.enabled", label: "Clipboard history", type: "toggle", help: "Kept by cliphist. Bar item: clipboard" },
                    { path: "clipboard.watch", label: "Record what you copy", type: "toggle",
                      help: "Runs wl-paste --watch cliphist store. Off if niri already starts it" },
                    { path: "clipboard.max_items", label: "Items shown", type: "number", min: 10, max: 2000, step: 10 },
                    { path: "clipboard.width", label: "Width", type: "slider", min: 300, max: 800, step: 10, unit: "px" }
                ]
            }
        ]
    },
    {
        id: "wallpaper", label: "Wallpaper", icon: "wallpaper",
        sections: [
            {
                title: "Wallpaper",
                fields: [
                    { path: "wallpaper.enabled", label: "Draw the wallpaper", type: "toggle", help: "Off if you use swww, swaybg or similar" },
                    { path: "wallpaper.dir", label: "Folder", type: "path", folder: true },
                    { path: "wallpaper.fit", label: "Fit", type: "choice", options: ["fill", "fit", "center", "stretch"] },
                    { path: "wallpaper.transition", label: "Crossfade", type: "slider", min: 0, max: 2000, step: 50, unit: "ms" },
                    { path: "wallpaper.backdrop", label: "Also in niri's overview backdrop", type: "toggle",
                      help: "Needs the layer-rule from examples/niri-binds.kdl" },
                    { path: "wallpaper.folder_picker", label: "Folder dialog", type: "argv", help: "The command \"Change\" runs; it prints the folder" },
                    { path: "wallpaper.outputs", label: "Per monitor", type: "outputs",
                      help: "Monitor name and image path. Or pick in the dashboard: Wallpapers, then a monitor" }
                ]
            }
        ]
    },
    {
        id: "dashboard", label: "Dashboard", icon: "dashboard",
        sections: [
            {
                title: "Dashboard",
                fields: [
                    { path: "dashboard.tabs", label: "Tabs", type: "order",
                      options: [{ key: "calendar", label: "Calendar" }, { key: "clock", label: "Clock" }, { key: "media", label: "Media" }, { key: "wallpapers", label: "Wallpapers" }] },
                    { path: "dashboard.width", label: "Width", type: "slider", min: 500, max: 1400, step: 10, unit: "px" },
                    { path: "dashboard.height", label: "Height", type: "slider", min: 360, max: 1000, step: 10, unit: "px" },
                    { path: "dashboard.calendar_media", label: "Now playing on the calendar tab", type: "toggle", help: "With the player's own volume" }
                ]
            },
            {
                title: "Calendar",
                fields: [
                    { path: "calendar.week_start", label: "Week starts on", type: "choice", options: [{ key: 1, label: "Monday" }, { key: 0, label: "Sunday" }] },
                    { path: "calendar.upcoming_days", label: "Upcoming looks ahead", type: "number", min: 1, max: 365, step: 1, unit: "days" },
                    { path: "calendar.dir", label: "Calendar folder (.ics)", type: "path", folder: true, placeholder: "~/.local/share/grimshell/calendar" }
                ]
            },
            {
                title: "Clock tab",
                fields: [
                    { path: "dashboard.clock.zones", label: "World clocks", type: "strings", placeholder: "Europe/Madrid", help: "IANA time zone names" },
                    { path: "dashboard.clock.timers", label: "Timer presets (minutes)", type: "strings", numbers: true, placeholder: "10" }
                ]
            }
        ]
    },
    {
        id: "spotlight", label: "Spotlight", icon: "search",
        sections: [
            {
                title: "Search",
                fields: [
                    { path: "spotlight.default_category", label: "Opens on", type: "choice",
                      options: [{ key: "all", label: "All" }, { key: "apps", label: "Apps" }, { key: "files", label: "Files" }, { key: "content", label: "Content" }] },
                    { path: "spotlight.roots", label: "Indexed folders", type: "strings", placeholder: "~/Documents" },
                    { path: "spotlight.max_results", label: "Results per category", type: "number", min: 5, max: 500, step: 5 },
                    { path: "spotlight.typos", label: "Tolerate typos in file names", type: "toggle" },
                    { path: "spotlight.open.files", label: "Open files with", type: "argv", placeholder: "default app",
                      help: "A command; {path}, {line} and {dir} are filled in. Empty: the default app" },
                    { path: "spotlight.open.content", label: "Open text matches with", type: "argv", placeholder: "default app",
                      help: "e.g. kitty hx {path}:{line}" }
                ]
            },
            {
                title: "Placement",
                fields: [
                    { path: "spotlight.width", label: "Width", type: "slider", min: 400, max: 1200, step: 10, unit: "px" },
                    { path: "spotlight.max_height", label: "Results height", type: "slider", min: 200, max: 900, step: 10, unit: "px" },
                    { path: "spotlight.position", label: "Height on screen", type: "slider", min: 0.05, max: 0.6, step: 0.01, percent: true,
                      help: "Where the search box sits; results grow below it" },
                    { path: "spotlight.icons", label: "App icons", type: "choice", options: [{ key: "color", label: "Their colours" }, { key: "theme", label: "Like the rest (Theme → App icons)" }] }
                ]
            }
        ]
    },
    {
        id: "controlcenter", label: "Control center", icon: "tune",
        sections: [
            {
                title: "Layout",
                fields: [
                    { path: "control_center.levels", label: "Levels", type: "order",
                      options: [{ key: "volume", label: "Volume" }, { key: "mic", label: "Microphone" }, { key: "brightness", label: "Brightness" }],
                      help: "Sliders at the top, always open" },
                    { path: "control_center.sections", label: "Sections", type: "order", options: ccSections,
                      help: "Two by two below; an open one takes the whole width. Clipboard needs cliphist" },
                    { path: "control_center.start_open", label: "Open when it opens", type: "set", options: ccSections,
                      help: "The rest start collapsed every time" },
                    { path: "control_center.quick", label: "Quick settings", type: "order",
                      options: [{ key: "dnd", label: "Do not disturb" }, { key: "awake", label: "Stay awake" }, { key: "airplane", label: "Airplane" },
                                { key: "mic", label: "Mic mute" }, { key: "dark", label: "Dark / light" }, { key: "night", label: "Night light" }, { key: "profile", label: "Power profile" }] },
                    { path: "night_light.temperature", label: "Night light warmth", type: "slider", min: 2500, max: 6000, step: 100, unit: "K",
                      help: "Screen colour temperature while night light is on; lower is warmer" },
                    { path: "control_center.power_profile", label: "Power profile switch", type: "toggle",
                      help: "Saver / Balanced / Performance above the quick settings (needs power-profiles-daemon)" },
                    { path: "control_center.collapsed", label: "Sound parts collapsed at first", type: "set",
                      options: [{ key: "sound.now_playing", label: "Now playing" }, { key: "sound.apps", label: "Applications" },
                                { key: "sound.output", label: "Output" }, { key: "sound.input", label: "Input" }],
                      help: "Afterwards they stay as you left them" },
                ]
            },
            {
                title: "Sizes",
                fields: [
                    { path: "control_center.width", label: "Width", type: "slider", min: 400, max: 1400, step: 10, unit: "px" },
                    { path: "control_center.height", label: "Maximum height", type: "number", min: 300, max: 2000, step: 10, unit: "px", nullable: true, nullLabel: "fit" },
                    { path: "control_center.scale", label: "Size of everything inside", type: "slider", min: 0.8, max: 1.5, step: 0.02, percent: true, help: "Text, rows and boxes, in the control center and the single panels" },
                    { path: "control_center.panel_width", label: "Single panels width", type: "slider", min: 280, max: 640, step: 10, unit: "px", help: "Wi-Fi / Bluetooth / sound / battery panels (bar status split)" },
                    { path: "control_center.split", label: "Levels share", type: "slider", min: 0.2, max: 0.8, step: 0.05, percent: true, help: "How much of the width the levels take beside quick settings" },
                    { path: "control_center.slider_height", label: "Volume / brightness sliders", type: "slider", min: 28, max: 72, step: 2, unit: "px" },
                    { path: "control_center.header_height", label: "Section headers", type: "slider", min: 28, max: 72, step: 2, unit: "px", help: "Also the height of a collapsed section" },
                    { path: "control_center.subheader_height", label: "Sub-section headers", type: "slider", min: 24, max: 60, step: 2, unit: "px" },
                    { path: "control_center.spacing", label: "Space between sections", type: "slider", min: 0, max: 24, step: 1, unit: "px" }
                ]
            }
        ]
    },
    {
        id: "sound", label: "Sound", icon: "volume_up",
        sections: [
            {
                title: "Volume",
                fields: [
                    { path: "audio.max_volume", label: "Maximum volume", type: "slider", min: 1, max: 1.5, step: 0.05, percent: true, help: "Above 100% boosts" },
                    { path: "audio.step", label: "Volume keys / scroll step", type: "slider", min: 0.01, max: 0.2, step: 0.01, percent: true },
                    { path: "audio.feedback", label: "Sound when changing volume with the keys", type: "toggle", help: "A short keycap click at the new level" },
                    { path: "audio.feedback_sound", label: "Feedback sound", type: "text", mono: true, placeholder: "grimshell's keycap click", help: "A .wav / .ogg file", when: "audio.feedback=true" },
                    { path: "control_center.sound", label: "Sound section shows", type: "order",
                      options: [{ key: "now_playing", label: "Now playing" }, { key: "apps", label: "Apps" }, { key: "output", label: "Output" }, { key: "input", label: "Input" }] }
                ]
            },
            {
                title: "On-screen indicator",
                fields: [
                    { path: "osd.enabled", label: "Show volume / brightness changes", type: "toggle" },
                    { path: "osd.position", label: "Position", type: "choice", options: [{ key: "bottom", label: "Bottom" }, { key: "top", label: "Top" }] },
                    { path: "osd.margin", label: "Distance from the edge", type: "slider", min: 0, max: 200, step: 2, unit: "px" },
                    { path: "osd.timeout", label: "Stays for", type: "slider", min: 500, max: 5000, step: 100, unit: "ms" }
                ]
            }
        ]
    },
    {
        id: "network", label: "Network", icon: "wifi",
        sections: [
            {
                title: "Wi-Fi and Bluetooth",
                fields: [
                    { path: "control_center.max_networks", label: "Networks listed", type: "number", min: 1, max: 30, step: 1 },
                    { path: "control_center.max_devices", label: "Bluetooth devices listed", type: "number", min: 1, max: 30, step: 1 },
                    { path: "control_center.max_clips", label: "Clipboard entries listed", type: "number", min: 1, max: 50, step: 1 }
                ]
            }
        ]
    },
    {
        id: "display", label: "Display", icon: "brightness_medium",
        sections: [
            {
                title: "Brightness",
                fields: [
                    { path: "brightness.step", label: "Brightness keys / scroll step", type: "slider", min: 0.01, max: 0.2, step: 0.01, percent: true },
                    { path: "brightness.min", label: "Lowest", type: "slider", min: 0, max: 0.2, step: 0.01, percent: true, help: "Keeps the screen from going fully dark" },
                    { path: "brightness.device", label: "Device", type: "text", mono: true, placeholder: "first backlight", help: "A brightnessctl device name" }
                ]
            }
        ]
    },
    {
        id: "notifications", label: "Notifications", icon: "notifications",
        sections: [
            {
                title: "Popups",
                fields: [
                    { path: "notifications.timeout", label: "Normal stay for", type: "slider", min: 1000, max: 20000, step: 500, unit: "ms" },
                    { path: "notifications.timeout_low", label: "Low priority stay for", type: "slider", min: 1000, max: 20000, step: 500, unit: "ms" },
                    { path: "notifications.timeout_critical", label: "Critical stay for", type: "number", min: 0, max: 120000, step: 1000, unit: "ms", help: "0 = until dismissed" },
                    { path: "notifications.max_popups", label: "At most on screen", type: "number", min: 1, max: 10, step: 1 },
                    { path: "notifications.dnd_critical", label: "Critical ones still pop up with Do Not Disturb", type: "toggle" },
                    { path: "notifications.width", label: "Width", type: "slider", min: 260, max: 600, step: 10, unit: "px" },
                    { path: "notifications.screen", label: "Screen", type: "text", mono: true, placeholder: "the focused one", help: "An output name, e.g. eDP-1" }
                ]
            },
            {
                title: "Center",
                fields: [
                    { path: "notifications.history", label: "Keep", type: "number", min: 20, max: 1000, step: 10, unit: "notifications" },
                    { path: "notifications.center_width", label: "Width from the bell", type: "slider", min: 300, max: 700, step: 10, unit: "px" },
                    { path: "notifications.center_width_large", label: "Width from a keybind", type: "slider", min: 300, max: 900, step: 10, unit: "px" }
                ]
            }
        ]
    },
    {
        id: "power", label: "Power and lock", icon: "power_settings_new",
        sections: [
            {
                title: "Battery",
                fields: [
                    { path: "battery.alerts", label: "Low battery alerts", type: "toggle", help: "Each fires once per discharge; plugging in clears them" },
                    { path: "battery.warn", label: "Heads-up at", type: "slider", min: 5, max: 50, step: 1, unit: "%", help: "A normal notification", when: "battery.alerts=true" },
                    { path: "battery.critical", label: "Stays on screen at", type: "slider", min: 3, max: 40, step: 1, unit: "%", help: "Until you close it with ×", when: "battery.alerts=true" },
                    { path: "battery.urgent", label: "Again at", type: "slider", min: 2, max: 30, step: 1, unit: "%", help: "Only if you closed the one before", when: "battery.alerts=true" },
                    { path: "battery.suspend", label: "Suspend at", type: "slider", min: 0, max: 15, step: 1, unit: "%", help: "0 = never. Saves your session before the battery dies", when: "battery.alerts=true" },
                    { path: "battery.low", label: "Bar icon turns red at", type: "slider", min: 5, max: 40, step: 1, unit: "%" },
                    { path: "battery.plug_sound", label: "Sound when the charger connects / disconnects", type: "toggle" }
                ]
            },
            {
                title: "When idle",
                fields: [
                    { path: "idle.enabled", label: "Act when idle", type: "toggle",
                      help: "Video players and the Awake quick setting pause it" },
                    { path: "idle.lock", label: "Lock the screen after", type: "choice", options: idleTimes, when: "idle.enabled=true" },
                    { path: "idle.screen_off", label: "Turn the screens off after", type: "choice", options: idleTimes, when: "idle.enabled=true" },
                    { path: "idle.suspend", label: "Suspend after", type: "choice", options: idleTimes, when: "idle.enabled=true" },
                    { path: "idle.lock_before_sleep", label: "Lock before the computer sleeps", type: "toggle",
                      help: "Lid closed, suspend key, systemctl suspend" }
                ]
            },
            {
                title: "Admin passwords",
                fields: [
                    { path: "polkit.enabled", label: "Ask for admin passwords", type: "toggle",
                      help: "grimshell\x27s polkit prompt. Turn off if another polkit agent runs (only one can)" }
                ]
            },
            {
                title: "Power menu",
                fields: [
                    { path: "powermenu.actions", label: "Actions", type: "order", options: powerActions },
                    { path: "powermenu.keys", label: "Shortcut keys", type: "keys", options: powerActions },
                    { path: "powermenu.confirm", label: "Ask twice before", type: "set", options: powerActions },
                    { path: "powermenu.width", label: "Width from the bar", type: "slider", min: 180, max: 480, step: 10, unit: "px" },
                    { path: "powermenu.width_large", label: "Width from a keybind", type: "slider", min: 180, max: 600, step: 10, unit: "px" }
                ]
            },
            {
                title: "Power commands",
                fields: [
                    { path: "powermenu.commands.lock", label: "Lock", type: "argv", placeholder: "grimshell's lock screen" },
                    { path: "powermenu.commands.suspend", label: "Suspend", type: "argv" },
                    { path: "powermenu.commands.hibernate", label: "Hibernate", type: "argv" },
                    { path: "powermenu.commands.logout", label: "Log out", type: "argv" },
                    { path: "powermenu.commands.reboot", label: "Restart", type: "argv" },
                    { path: "powermenu.commands.poweroff", label: "Power off", type: "argv" }
                ]
            },
            {
                title: "Lock screen",
                fields: [
                    { path: "lock.time_format", label: "Time format", type: "strftime" },
                    { path: "lock.date_format", label: "Date format", type: "strftime" },
                    { path: "lock.blur", label: "Wallpaper blur", type: "slider", min: 0, max: 1, step: 0.01, percent: true },
                    { path: "lock.dim", label: "Wallpaper darkening", type: "slider", min: 0, max: 1, step: 0.01, percent: true },
                    { path: "lock.actions", label: "Buttons", type: "order", options: powerActions.filter(a => a.key !== "lock") },
                    { path: "lock.avatar", label: "Avatar image", type: "path", placeholder: "~/.face" },
                    { path: "lock.pam", label: "PAM service", type: "text", mono: true, help: "Checks the password; login works on most systems" }
                ]
            }
        ]
    },
    {
        id: "about", label: "About", icon: "info",
        sections: []
    }
];

function options(f, themes) {
    const o = f.options === "themes" ? themes : (f.options ?? []);
    return o.map(x => typeof x === "object" ? x : { key: x, label: String(x) });
}

// "theme.source=matugen" against the current values
function visible(when, value) {
    if (!when)
        return true;
    const [path, want] = when.split("=");
    return String(value(path)) === want;
}

// every field whose label / path / help / section matches
function search(q) {
    q = q.trim().toLowerCase();
    if (!q)
        return [];
    const out = [];
    for (const p of pages)
        for (const s of p.sections)
            for (const f of s.fields)
                if ([f.label, f.path, f.help ?? "", s.title, p.label].some(t => t.toLowerCase().includes(q)))
                    out.push(Object.assign({ page: p.label, section: s.title }, f));
    return out;
}
