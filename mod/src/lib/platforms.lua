-- Space platforms: state, position, speed and hub stocks for every
-- surface that has a LuaSpacePlatform.

---@param fn fun(): any
---@return any
local function safe(fn)
  local ok, value = pcall(fn)
  return ok and value or nil
end

---@param platform LuaSpacePlatform
---@return table<string, any>
local function entry_of(platform, surface)
  local hub = safe(function() return platform.hub end)
  local stocks = {}
  if hub and hub.valid then
    local inv = safe(function() return hub.get_main_inventory() end)
    if inv then
      for _, stack in ipairs(safe(function() return inv.get_contents() end) or {}) do
        stocks[#stocks + 1] = {name = stack.name, count = stack.count}
      end
    end
  end
  local damaged = {}
  for _, tile in ipairs(safe(function() return platform.damaged_tiles end) or {}) do
    damaged[#damaged + 1] = {position = tile.position, damage = tile.damage}
  end
  return {name = platform.name, state = safe(function() return platform.state end),
    ---@diagnostic disable-next-line: undefined-field
    position = safe(function() return platform.surface and platform.surface.position end),
    speed = safe(function() return platform.speed end),
    damage = damaged, hub_stocks = stocks,
    unit_number = safe(function() return hub and hub.unit_number end),
    surface_index = surface.index}
end

---@return table<string, any>
local function list_platforms()
  local out = {}
  for _, surface in pairs(game.surfaces) do
    if surface.platform then out[#out + 1] = entry_of(surface.platform, surface) end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return {platforms = out, total = #out}
end

return {
  list_platforms = list_platforms,
}
