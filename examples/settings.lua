-- grimshell settings — plain data.
-- The settings GUI reads and rewrites this file; you can edit it by hand too.
-- Anything not set here uses the built-in defaults (`grimshell dump` shows the result).
-- Put logic, custom widgets and hooks in init.lua instead.
return {
  theme = {
    source = "palette", -- or "matugen": Material You from the wallpaper / an image / a colour
    -- matugen = { scheme = "tonal-spot", contrast = 0 }, -- monochrome, vibrant, expressive, … (see `grimshell dump`)
    palette = "catppuccin-mocha",
    mode = "dark", -- "dark" | "light" | "auto"
    icons = "mono",
  },

  bar = {
    height = 34,
    items_style = "plain", -- or "islands"
    -- Items: "id" or { "id", at = <0-100>, ...options }.
    -- `at` pins an item's centre at that % of the bar width; items keep their
    -- order and are pushed apart so they never overlap.
    left = { "workspaces" },
    center = { { "clock", format = "%d/%m/%Y  %H:%M" }, "privacy" },
    right = { "tray", "status", "notifications", "power" },
  },

  powermenu = {
    keys = { lock = "l", suspend = "s", logout = "e", reboot = "r", poweroff = "p" },
  },
}
