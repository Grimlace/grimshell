-- Dev config: exercises the Lua API. Edit while `just dev` runs to see live reload.
local qs = require("qs")

qs.set("clock.tooltip_format", "%A %d %B %Y")
-- the clock may have been moved (e.g. in the settings GUI): only if it is there
local clock = qs.bar.center:get("clock")
if clock then clock.format = "%d/%m/%Y  %H:%M" end


-- A custom widget pinned at 30% of the bar. Click: +1, right click: reset,
-- scroll: +/-1. It also counts focused-window changes coming from niri.
local count, focus_changes = 0, 0
qs.widget("counter", {
  interval = 5000,
  render = function()
    return {
      icon = "bolt",
      text = ("%d · %d focus"):format(count, focus_changes),
      color = count > 5 and "warning" or "text",
      tooltip = "click +1 · right click reset · scroll ±1",
    }
  end,
  on_click = function(button)
    if button == "right" then count = 0 else count = count + 1 end
  end,
  on_scroll = function(dir) count = count + dir end,
})
-- qs.bar.left:insert({ "counter", at = 30 })   -- uncomment to place it on the bar

qs.on("window_focus", function(w)
  focus_changes = focus_changes + 1
  qs.refresh("counter")
end)

print("init.lua loaded")
