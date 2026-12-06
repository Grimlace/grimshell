-- grimshell prelude: builds the `qs` API. Called with (native, defaults).
local native, defaults = ...

---------------------------------------------------------------- helpers
local List = {}
List.__index = List
List.__name = "qs.List"

local function is_seq(t)
  local n = #t
  if n == 0 then return false end
  local count = 0
  for _ in pairs(t) do count = count + 1 end
  return count == n
end

local function is_list(t) return type(t) == "table" and getmetatable(t) == List end

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return setmetatable(out, getmetatable(v))
end

-- Recursively mark plain sequences as Lists (gives them :remove, :insert_after ...).
local function listify(v)
  if type(v) ~= "table" or type(getmetatable(v)) == "table" and getmetatable(v) ~= List then
    return v
  end
  for k, x in pairs(v) do v[k] = listify(x) end
  if is_seq(v) then setmetatable(v, List) end
  return v
end

local function merge(base, over)
  if type(over) ~= "table" then return copy(over) end
  if type(base) ~= "table" or is_list(base) or is_seq(over) then
    local out = listify(copy(over))
    if is_list(base) and next(out) == nil then setmetatable(out, List) end
    return out
  end
  local out = copy(base)
  for k, v in pairs(over) do out[k] = merge(base[k], v) end
  return out
end

local function equal(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

-- Paths whose final value differs from what settings.lua produced => "locked by init.lua".
local function diff(a, b, path, out)
  if type(a) == "table" and type(b) == "table" and not is_list(a) and not is_list(b) then
    local seen = {}
    for k, v in pairs(a) do
      seen[k] = true
      diff(v, b[k], path == "" and tostring(k) or path .. "." .. tostring(k), out)
    end
    for k, v in pairs(b) do
      if not seen[k] then diff(nil, v, path == "" and tostring(k) or path .. "." .. tostring(k), out) end
    end
  elseif not equal(a, b) then
    out[#out + 1] = path
  end
  return out
end

-- "bar.center[1].format" -> { "bar", "center", 1, "format" }
local function parse_path(path)
  local parts = {}
  for seg in path:gmatch("[^%.]+") do
    local name, rest = seg:match("^([^%[]*)(.*)$")
    if name ~= "" then parts[#parts + 1] = name end
    for idx in rest:gmatch("%[(%d+)%]") do parts[#parts + 1] = tonumber(idx) end
  end
  return parts
end

---------------------------------------------------------------- List API
local function item_id(it)
  if type(it) == "table" then return it.id or it[1] end
  return it
end

function List:index(id)
  for i, it in ipairs(self) do if item_id(it) == id then return i end end
end
function List:has(id) return self:index(id) ~= nil end
function List:remove(id)
  local i = type(id) == "number" and id or self:index(id)
  if i then return table.remove(self, i) end
end
function List:insert(a, b)
  if b == nil then table.insert(self, a) else table.insert(self, a, b) end
  return self
end
function List:insert_after(id, item)
  local i = self:index(id)
  table.insert(self, i and i + 1 or #self + 1, item)
  return self
end
function List:insert_before(id, item)
  table.insert(self, self:index(id) or 1, item)
  return self
end
function List:move(id, pos)
  local it = self:remove(id)
  if it ~= nil then table.insert(self, math.min(pos, #self + 1), it) end
  return self
end
-- Returns the item as a table (upgrading a bare "id" in place) so options can be set:
--   qs.bar.center:get("clock").format = "%Y-%m-%d"
function List:get(id)
  local i = self:index(id)
  if not i then return nil end
  if type(self[i]) ~= "table" then self[i] = { self[i] } end
  return self[i]
end

---------------------------------------------------------------- qs
local config = listify(copy(defaults))
local settings_snapshot = copy(config)
local widgets, handlers = {}, {}

local qs = {}
qs.List = List
qs.list = function(t) return listify(t or setmetatable({}, List)) end
qs.paths = native.paths

function qs.get(path)
  local cur = config
  for _, k in ipairs(parse_path(path)) do
    if type(cur) ~= "table" then return nil end
    cur = cur[k]
  end
  return cur
end

function qs.set(path, value)
  local parts = parse_path(path)
  assert(#parts > 0, "qs.set: empty path")
  local cur = config
  for i = 1, #parts - 1 do
    local k = parts[i]
    if type(cur[k]) == "string" and is_list(cur) then
      cur[k] = { cur[k] } -- bare list item ("clock") becomes { "clock" } when addressed into
    elseif type(cur[k]) ~= "table" then
      cur[k] = {}
    end
    cur = cur[k]
  end
  cur[parts[#parts]] = listify(copy(value))
end

function qs.widget(id, spec)
  assert(type(id) == "string", "qs.widget: id must be a string")
  assert(type(spec) == "table", "qs.widget: spec must be a table")
  widgets[id] = spec
end

function qs.on(event, fn)
  assert(type(fn) == "function", "qs.on: handler must be a function")
  handlers[event] = handlers[event] or {}
  table.insert(handlers[event], fn)
end

-- Ask the shell to re-render a widget now (e.g. from a qs.on hook).
function qs.refresh(id) native.refresh(id) end

function qs.exec(cmd) return native.exec(cmd) end
function qs.spawn(cmd) native.spawn(cmd) end
function qs.log(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  native.log(table.concat(parts, "\t"))
end
print = qs.log

-- qs.bar, qs.clock ... resolve live to config sections.
setmetatable(qs, {
  __index = function(_, k) return config[k] end,
  __newindex = function(_, k, v) config[k] = listify(copy(v)) end,
})

package.preload["qs"] = function() return qs end
_G.qs = qs

---------------------------------------------------------------- driver
local M = {}

function M.load_settings(user)
  if user ~= nil then
    assert(type(user) == "table", "settings.lua must return a table")
    config = merge(listify(copy(defaults)), user)
  end
  settings_snapshot = copy(config)
end

local function normalize_items(list)
  local out = {}
  for _, it in ipairs(list or {}) do
    local item = {}
    if type(it) == "table" then
      for k, v in pairs(it) do if k ~= 1 then item[k] = v end end
    end
    item.id = item_id(it)
    out[#out + 1] = item
  end
  return setmetatable(out, List)
end

function M.finish()
  local locked = setmetatable(diff(settings_snapshot, config, "", {}), List)
  local out = copy(config)
  if type(out.bar) == "table" then
    for _, side in ipairs({ "left", "center", "right" }) do
      out.bar[side] = normalize_items(out.bar[side])
    end
  end
  local wmeta = {}
  for id, spec in pairs(widgets) do
    wmeta[id] = {
      interval = spec.interval,
      clickable = spec.on_click ~= nil,
      scrollable = spec.on_scroll ~= nil,
    }
  end
  local events = setmetatable({}, List)
  for ev in pairs(handlers) do events[#events + 1] = ev end
  return { config = out, locked = locked, widgets = wmeta, events = events }
end

-- Widget render: spec.render() may return a string or
-- { text, icon, color, tooltip, visible }.
function M.render(id)
  local spec = widgets[id]
  if not spec or type(spec.render) ~= "function" then return nil end
  local r = spec.render()
  if type(r) ~= "table" then r = { text = r ~= nil and tostring(r) or "" } end
  if r.visible == nil then r.visible = true end
  return r
end

-- Mouse input. Handlers: on_click(button) for left/middle/right,
-- on_scroll(dir) for scroll_up/scroll_down. Return false to skip re-render.
function M.input(id, button)
  local spec = widgets[id]
  if not spec then return false end
  if button:match("^scroll_") then
    if spec.on_scroll then return spec.on_scroll(button == "scroll_up" and 1 or -1) end
  elseif spec.on_click then
    return spec.on_click(button)
  end
  return false
end

function M.dispatch(name, data)
  for _, fn in ipairs(handlers[name] or {}) do fn(data) end
end

M.List = List
return M
