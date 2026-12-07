-- Built-in defaults. User settings.lua is deep-merged on top of this;
-- lists (sequences) are replaced wholesale, tables are merged key by key.
return {
  theme = {
    source = "palette",                 -- "palette" (theme files below) | "matugen" (Material You)
    palette = "catppuccin-mocha",       -- dark theme: themes/<name>.json or built-in (`grimshell themes`)
    light_palette = "catppuccin-latte", -- used when mode is "light" (or "auto" + light system)
    mode = "dark",                      -- "dark" | "light" | "auto" (follow system colour scheme)
    sync_system = true,                 -- also set the GNOME/GTK colour scheme when toggling
    colors = {},   -- override roles or tokens: { primary = "blue", hover = "#ffffff10" }
    -- font = "JetBrains Mono",         -- one font for everything, or per role:
    fonts = { ui = "Inter", mono = "JetBrains Mono", clock = "JetBrains Mono" },
    font_size = 13,
    icon_font = "Material Symbols Rounded",
    icon_size = 16,
    icons = "mono",                     -- "mono" (tinted to the palette) | "color"
    radius = { sm = 7, md = 12, lg = 16 },
    -- transparency and strengths, 0..1 (0.86 or 86 both work)
    look = {
      bar = 0.86,     -- bar background opacity (0 = fully transparent)
      panels = 0.95,  -- control center, dashboard, spotlight, menus, notifications
      cards = nil,    -- blocks inside panels; nil = 0.55 dark / 0.7 light
      islands = 0.75, -- bar item capsules (bar.items_style = "islands")
      lock = 0.72,    -- password box and buttons on the lock screen
      borders = 1.0,  -- borders and dividers (0 = none)
      shadows = 1.0,  -- panel shadows (0 = none)
      glow = 1.0,     -- accent glow (active workspace)
      dim = 0.3,      -- screen dimming behind spotlight / the power menu
    },
    -- animation durations in ms; speed multiplies all of them (0 = no animations,
    -- 2 = twice as slow). spring = slight overshoot on things that move.
    motion = { speed = 1.0, fast = 90, normal = 160, slow = 260, spring = true },
    -- used with source = "matugen" (needs matugen installed; your own matugen
    -- config and templates are not touched). Light/dark both come from it.
    matugen = {
      image = nil,            -- image path; nil = the current wallpaper
      color = nil,            -- or a seed colour, e.g. "#7aa2f7" (wins over image)
      scheme = "tonal-spot",  -- content | expressive | fidelity | fruit-salad | monochrome |
                              -- neutral | rainbow | tonal-spot | vibrant
      contrast = 0,           -- -1 (soft) … 0 (standard) … 1 (high)
      pick = "saturation",    -- which image colour seeds it: darkness | lightness | saturation |
                              -- less-saturation | value, or 0-4 (0 = most dominant)
      semantic = { warning = "#f9a825", success = "#43a047", info = "#29b6f6" }, -- blended into the scheme
    },
  },

  bar = {
    style = "full",   -- "full" | (future) "islands": the bar itself
    items_style = "plain", -- "plain" | "islands": a capsule behind each item
    background = nil, -- the bar's own colour (a role or "#rrggbb"); nil = the theme's
    foreground = nil, -- its icons and text; nil = the theme's
    position = "top",
    height = 34,
    margin = 0,       -- gap between bar and screen edges
    radius = 0,
    padding = 10,     -- inner horizontal padding
    spacing = 4,      -- gap between items (items have their own padding)
    border = true,    -- hairline on the inner edge
    scroll = "workspaces", -- wheel on empty bar space: "workspaces" (that monitor's) | "volume" | "none"
    font_size = nil,  -- text size in the bar; nil = theme.font_size
    icon_size = nil,  -- icon size in the bar; nil = theme.icon_size
    -- Items: "id" or { "id", at = <0-100 %>, ...item options }.
    -- `at` anchors the item's centre at that % of the bar width; the layout
    -- keeps order and pushes items apart so they never overlap.
    -- also available: "window_title", "audio", "network", "bluetooth", "battery",
    -- "launcher", "weather", "clipboard", "keyboard" (layout; hidden with one layout)
    -- "privacy" only shows while an app uses the mic, camera or screen
    left = { "workspaces" },
    center = { "clock", "privacy" },
    right = { "tray", "status", "notifications", "power" },
  },

  workspaces = {
    show_empty = true,    -- show workspaces with no windows
    hover_preview = true, -- hovering a dot lists its windows
    dot_size = 8,
    active_width = 24,
  },

  window_title = {
    max_width = 360,
    show_icon = true,
  },

  tray = {
    icon_size = nil, -- nil = bar.icon_size
    native_menu = false, -- true: the app's own (toolkit) menu instead of grimshell's
  },

  weather = {                     -- the "weather" bar item and the calendar tab
    enabled = true,
    -- where: a place name ("Santo Domingo", "Madrid, Spain"), looked up with
    -- Open-Meteo in your language; or { lat = 18.47, lon = -69.89, name = "Home" };
    -- nil = guessed from your IP address (ipapi.co), city level
    location = nil,
    units = "metric",             -- "metric" (°C, km/h) | "imperial" (°F, mph)
    interval = 30,                -- minutes between updates
  },

  clipboard = {                   -- history with cliphist (the "clipboard" bar item, IPC clipboard toggle)
    enabled = true,
    watch = true,                 -- run `wl-paste --watch cliphist store`; false if niri already does
    max_items = 200,              -- shown in the list (cliphist keeps its own max)
    width = 440,
  },

  clock = {
    format = "%d/%m/%Y  %H:%M", -- 24 h; e.g. "%Y-%m-%d", "%m/%d/%Y  %I:%M %p", "%a %d %b  %H:%M"
    font = "clock",       -- font role or family name
    tooltip_format = "%A, %d %B %Y",
    locale = nil, -- nil = system locale
  },

  wallpaper = {
    enabled = true,                -- false: don't draw one (use swww, swaybg, … instead)
    dir = "~/Pictures/Wallpapers", -- starting folder; "Change" in the dashboard picks another
    fit = "fill",                  -- fill | fit | center | stretch (the dashboard toggle wins)
    transition = 600,              -- crossfade, ms
    backdrop = true,               -- also draw it for niri's overview backdrop (needs the
                                   -- layer-rule in examples/niri-binds.kdl)
    folder_picker = { "zenity", "--file-selection", "--directory", "--title=Wallpaper folder" },
    outputs = {},                  -- per monitor: { ["DP-1"] = "~/Pictures/a.jpg" }; picking one
                                   -- in the dashboard for "this monitor" wins over these
  },

  dashboard = {                    -- opens from the clock
    tabs = { "calendar", "clock", "media", "wallpapers" },
    width = 860,
    height = 580,
    calendar_media = true,         -- now playing + its volume on the calendar tab
    clock = {
      zones = { "UTC", "America/New_York", "Europe/Madrid", "Asia/Tokyo" }, -- IANA names
      timers = { 1, 5, 25 },       -- timer presets, minutes
    },
  },

  calendar = {
    dir = nil,          -- folder of .ics files; nil = ~/.local/share/grimshell/calendar
                        -- (any .ics works, e.g. exports; events made here are one file each)
    week_start = 1,     -- 1 = Monday, 0 = Sunday
    upcoming_days = 30, -- how far the "Upcoming" list looks ahead
  },

  spotlight = {
    roots = { "~" },      -- indexed folders (hidden dirs skipped; .gitignore / .ignore respected)
    -- "default" = default app (xdg-open), or an argv list with {path} {line} {dir},
    -- e.g. content = { "kitty", "hx", "{path}:{line}" }
    open = { apps = "default", files = "default", content = "default" },
    max_results = 50,
    icons = "color",      -- app icons in their colours; "theme" = follow theme.icons
    typos = false,        -- true: keep fff's typo-tolerant (looser) file matches
    default_category = "all", -- "all" | "apps" | "files" | "content"
    width = 640,
    max_height = 440,     -- results list
    position = 0.3,       -- top of the search box (fraction of screen height); it stays
                          -- there and results grow downwards
  },

  status = {
    -- "mesh": one button for network · bluetooth · volume · battery that opens
    -- the control center; "split": a button each, opening just its own panel
    mode = "mesh",
  },

  control_center = {
    width = 820,  -- px, clamped to the screen
    height = nil, -- px cap; nil = fit content (up to the screen)
    -- always open at the top: sliders (any order/subset): volume, mic, brightness
    levels = { "volume", "mic", "brightness" },
    quick = { "dnd", "awake", "airplane", "mic", "dark", "night" }, -- quick setting tiles (also: profile)
    power_profile = true, -- the Saver / Balanced / Performance switch above the tiles
    -- below, two by two (any order/subset): wifi, bluetooth, sound, displays, clipboard
    -- all collapsed each time it opens; an open one takes the whole width
    sections = { "wifi", "bluetooth", "sound", "displays", "clipboard" },
    start_open = { },     -- sections open when it opens
    sound = { "now_playing", "apps", "output", "input" }, -- sound sub-sections
    collapsed = { "sound.output", "sound.input" }, -- sub-sections initially collapsed
    max_networks = 8,
    max_devices = 8,
    max_clips = 10,       -- clipboard history entries shown (needs cliphist)
    -- sizes
    scale = 1.12,          -- everything inside larger / smaller (text, rows, boxes)
    panel_width = 380,     -- the single-section panels (status.mode = "split")
    split = 0.5,           -- the levels' share of the width beside quick settings
    slider_height = 40,    -- volume / brightness sliders
    header_height = 48,    -- section headers (= a collapsed section's height)
    subheader_height = 34, -- sound's sub-sections
    spacing = 8,           -- between sections
  },

  notifications = {
    -- only one notification server can run: stop mako / dunst / swaync /
    -- another shell's notifications, or grimshell can't receive any
    timeout = 5000,          -- ms a popup stays (when the app doesn't say)
    timeout_low = 3000,
    timeout_critical = 0,    -- 0 = until dismissed
    max_popups = 4,
    dnd_critical = true,     -- critical ones still pop up with Do Not Disturb on
    history = 100,           -- kept in the center (and across restarts)
    width = 360,             -- popup width
    center_width = 400,      -- center opened from the bell
    center_width_large = 560, -- center opened by keybind (centred)
    screen = nil,            -- output name for popups; nil = the focused one
  },

  night_light = {
    temperature = 4000, -- kelvin while on (lower = warmer); needs gammastep
  },

  osd = {
    enabled = true,       -- volume / brightness / mic indicator
    position = "bottom",  -- "bottom" | "top"
    margin = 48,
    timeout = 1500,       -- ms
  },

  audio = {
    max_volume = 1.0, -- allow > 1.0 to boost
    step = 0.05,      -- volume keys / scroll step
    feedback = true,  -- a short blip after the volume keys, at the new level
    feedback_sound = nil, -- your own sound file instead of grimshell's
  },

  brightness = {
    device = nil,     -- brightnessctl device (nil = first backlight)
    step = 0.05,
    min = 0.01,
  },

  powermenu = {
    -- order shown; also available: "hibernate"
    actions = { "lock", "suspend", "logout", "reboot", "poweroff" },
    -- one key runs the action straight away (no Enter needed)
    keys = { lock = "l", suspend = "s", hibernate = "h", logout = "e", reboot = "r", poweroff = "p" },
    -- actions that need a second press (key or click) to run, e.g. { "poweroff", "reboot" }
    confirm = {},
    commands = {
      lock = nil, -- nil = grimshell's lock screen
      suspend = { "systemctl", "suspend" },
      hibernate = { "systemctl", "hibernate" },
      logout = { "niri", "msg", "action", "quit", "--skip-confirmation" },
      reboot = { "systemctl", "reboot" },
      poweroff = { "systemctl", "poweroff" },
    },
    width = 260,       -- from the bar button
    width_large = 340, -- opened by keybind (centred)
  },

  -- Window looks in niri, from the theme (borders follow matugen / dark-light).
  -- grimshell writes them to `file`; include it once at the END of your niri
  -- config so it wins:  include "grimshell.kdl"
  -- Colours: a theme role ("primary", "secondary", "tertiary", "outline",
  -- "outlineVariant", "error", "surfaceHigh" …) or "#rrggbb[aa]".
  niri = {
    enabled = true,
    file = "~/.config/niri/grimshell.kdl",
    gaps = 8,             -- space between windows, px; nil = leave it to the niri config
    radius = 12,          -- window corner radius, px; nil = leave it to the niri config
    border = {
      enabled = true,
      width = 2,
      active = "primary",
      gradient = nil,     -- a second colour, e.g. "tertiary": the active border fades into it
      angle = 45,
      inactive = "outlineVariant",
      urgent = "error",
    },
    focus_ring = {        -- drawn outside the border; usually one or the other
      enabled = false,
      width = 2,
      active = "primary",
      inactive = "outlineVariant",
      urgent = "error",
    },
    shadow = {
      enabled = true,
      color = "shadow",
      opacity = 0.45,
      softness = 30,
      spread = 5,
      offset = 5,
    },
  },

  -- after this many minutes without input; 0 = never. Apps that keep the
  -- screen on (video) and the "Awake" quick setting pause all of it.
  battery = {
    low = 15,          -- the bar icon turns red
    alerts = true,     -- low battery notifications:
    warn = 20,         --   a normal one
    critical = 15,     --   one that stays until you close it (×)
    urgent = 10,       --   another, only if you closed the critical one
    suspend = 5,       --   suspend (after a 10 s warning) so it doesn't die; 0 = never
    plug_sound = true, -- a chime when the charger connects / disconnects
  },

  idle = {
    enabled = true,
    lock = 5,
    screen_off = 10,
    suspend = 0,
    lock_before_sleep = true, -- lock when the machine suspends (lid, key, systemctl)
  },

  polkit = {
    enabled = true, -- grimshell answers admin password prompts (turn off if
                    -- another polkit agent runs; only one can)
  },

  lock = {
    time_format = "%H:%M",
    date_format = "%A, %d %B",
    pam = "login",        -- PAM service checked for the password
    pam_dir = nil,        -- nil = /etc/pam.d
    blur = 0.7,           -- wallpaper blur, 0..1
    dim = 0.25,           -- wallpaper darkening, 0..1
    actions = { "logout", "reboot", "poweroff" }, -- buttons (press twice); powermenu.commands
    avatar = "~/.face",   -- shown above the password box when it exists
  },
}
