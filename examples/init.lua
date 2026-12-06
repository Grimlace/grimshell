-- grimshell init.lua — logic and scripting. Runs after settings.lua.
-- Anything changed here wins over settings.lua, and the settings GUI shows
-- it as "set in init.lua". Saving this file reloads the shell config live.
local qs = require("qs")

-- Examples:
-- qs.set("clock.format", "%Y-%m-%d %H:%M")
-- local clock = qs.bar.center:get("clock"); if clock then clock.format = "%m-%d-%Y" end
-- qs.bar.right:remove("battery")
-- qs.bar.left:insert_after("workspaces", { "clock", at = 30 })
-- if os.getenv("HOSTNAME") == "desktop" then qs.bar.right:remove("brightness") end

-- Custom bar widget. render() returns a string or
-- { text, icon (Material Symbols name), color (theme role / palette name / #hex), tooltip, visible }.
-- qs.widget("cpu_temp", {
--   interval = 2000,
--   render = function()
--     local t = tonumber(qs.exec("cat /sys/class/thermal/thermal_zone0/temp")) / 1000
--     return { icon = "thermostat", text = ("%d°"):format(t), color = t > 80 and "error" or "text" }
--   end,
--   on_click = function(button) qs.spawn({ "kitty", "btop" }) end,
--   on_scroll = function(dir) end, -- +1 up, -1 down
-- })
-- qs.bar.right:insert_before("tray", "cpu_temp")       -- in a row...
-- qs.bar.left:insert({ "cpu_temp", at = 70 })          -- ...or pinned at 70% of the bar

-- Hooks: "window_focus" ({ id, app_id, title, workspace_id }), "workspace" ({ id, idx, name, output })
-- qs.on("window_focus", function(w) qs.refresh("cpu_temp") end)
