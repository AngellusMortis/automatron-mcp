local agent = require("lib.agent")
local scopes = require("lib.scopes")
local operations = {}

---@param fn fun(): any
---@return any
local function safe(fn)
  local ok, value = pcall(fn)
  return ok and value or nil
end

---@param a LuaEntity
---@param id defines.inventory
---@return (ItemWithQualityCount)[]?
local function contents_of(a, id)
  return safe(function()
    local inv = a.get_inventory(id)
    return inv and inv.get_contents() or nil
  end)
end

---@param a LuaEntity
---@return table<string, any>[]?
local function equipment_of(a)
  local armor = safe(function()
    local inv = a.get_inventory(defines.inventory.character_armor)
    return inv and inv[1]
  end)
  local grid = armor and safe(function() return armor.grid end)
  if not grid then return nil end
  local out = {}
  for _, eq in ipairs(safe(function() return grid.equipment end) or {}) do
    out[#out + 1] = {name = eq.name, quality = safe(function() return eq.quality.name end),
      energy = safe(function() return eq.energy end),
      shape = safe(function() return eq.shape end),
      position = safe(function() return eq.position end)}
  end
  return out
end

---@param a LuaEntity
---@return table<string, any>
local function attributes_of(a)
  local f = a.force
  return {crafting_speed_modifier = safe(function() return f.manual_crafting_speed_modifier end),
    mining_speed_modifier = safe(function() return f.manual_mining_speed_modifier end),
    running_speed_modifier = safe(function() return f.character_running_speed_modifier end),
    crafting_speed = safe(function() return a.crafting_speed end),
    health_bonus = safe(function() return f.character_health_bonus end),
    reach_distance_bonus = safe(function() return f.character_reach_distance_bonus end),
    resource_reach_distance_bonus = safe(function() return f.character_resource_reach_distance_bonus end),
    build_distance_bonus = safe(function() return f.character_build_distance_bonus end),
    item_pickup_distance_bonus = safe(function() return f.character_item_pickup_distance_bonus end),
    item_drop_distance_bonus = safe(function() return f.character_item_drop_distance_bonus end),
    loot_pickup_distance_bonus = safe(function() return f.character_loot_pickup_distance_bonus end),
    inventory_slots_bonus = safe(function() return f.character_inventory_slots_bonus end),
    trash_slot_count = safe(function() return f.character_trash_slot_count end)}
end

---@param a LuaEntity
---@return table<string, any>[]
local function alerts_of(a)
  local groups = {}
  local player = nil
  for _, candidate in pairs(game.players) do
    if candidate.connected and candidate.force == a.force then player = candidate break end
  end
  if not player then return {} end
  local by_surface = safe(function() return player.get_alerts() end) or {}
  for _, by_type in pairs(by_surface) do
    for type_name, list in pairs(by_type) do
      local first = list[1]
      if first then
        local key = type_name
        if not groups[key] then
          groups[key] = {type = type_name, count = 0,
            example = {entity = safe(function() return first.target and first.target.name end),
              position = first.position, tick = first.tick}}
        end
        groups[key].count = groups[key].count + #list
      end
    end
  end
  local out = {}
  for _, group in pairs(groups) do out[#out + 1] = group end
  table.sort(out, function(x, y)
    if x.count ~= y.count then return x.count > y.count end
    return x.example.tick < y.example.tick
  end)
  return out
end

---@class PlayerStatusResult
---@field unit_number integer
---@field surface string
---@field position MapPosition
---@field name_tag string
---@field color Color
---@field health number
---@field inventory (ItemWithQualityCount)[]
---@field crafting_queue (CraftingQueueItem)[]
---@field action AgentAction?
---@field last_action AgentAction?
---@field detail string?
---@field armor (ItemWithQualityCount)[]?
---@field equipment table<string, any>[]?
---@field guns (ItemWithQualityCount)[]?
---@field ammo (ItemWithQualityCount)[]?
---@field alerts table<string, any>[]
---@field attributes table<string, any>

---@class AgentAction
---@field id string
---@field type string
---@field status string
---@field detail string?

---@param s AutomatronState
---@return PlayerStatusResult
operations.player_status = function(s)
  local a = agent.alive(s)
  return {unit_number = a.unit_number, surface = a.surface.name, position = a.position,
          name_tag = a.name_tag, color = a.color,
          health = a.health, inventory = a.get_main_inventory().get_contents(),
          crafting_queue = a.crafting_queue,
          armor = contents_of(a, defines.inventory.character_armor),
          equipment = equipment_of(a),
          guns = contents_of(a, defines.inventory.character_guns),
          ammo = contents_of(a, defines.inventory.character_ammo),
          alerts = alerts_of(a),
          attributes = attributes_of(a),
          action = s.action and {id = s.action.id, type = s.action.type, status = s.action.status} or nil,
          last_action = s.last_action and {id = s.last_action.id, type = s.last_action.type,
                          status = s.last_action.status, detail = s.last_action.detail} or nil}
end

---@class RespawnPlayerResult
---@field respawned boolean
---@field unit_number uint64?
---@field surface string
---@field position MapPosition

---@param s AutomatronState
---@return RespawnPlayerResult
operations.respawn_player = function(s)
  if not scopes.enabled("player") then error("player scope is disabled") end
  if agent.is_alive(s) then
    ---@diagnostic disable: need-check-nil, assign-type-mismatch
    local result = {respawned = false, unit_number = s.agent.unit_number,
            surface = s.agent.surface.name, position = s.agent.position}
    ---@diagnostic enable: need-check-nil, assign-type-mismatch
    return result
  end
  agent.schedule_respawn(s)
  local character, err = agent.spawn(s)
  if not character then
    s.respawn_error, s.respawn_tick = err, game.tick + 60
    error(err .. "; automatic retry in 60 game ticks")
  end
  ---@diagnostic disable: assign-type-mismatch
  local result = {respawned = true, unit_number = character.unit_number,
          surface = character.surface.name, position = character.position}
  ---@diagnostic enable: assign-type-mismatch
  return result
end

---@class RenamePlayerResult
---@field name string

---@param s AutomatronState
---@param p OperationParams
---@return RenamePlayerResult
operations.rename_player = function(s, p)
  if not scopes.enabled("player") then error("player scope is disabled") end
  local name = type(p.name) == "string" and p.name:match("^%s*(.-)%s*$") or nil
  assert(name and name ~= "" and #name <= agent.MAX_NAME_LENGTH,
    "name must be a non-empty string of at most " .. agent.MAX_NAME_LENGTH .. " characters")
  agent.nameplate(s).name = name
  agent.apply_nameplate(s)
  agent.refresh_chart_tag(s)
  return {name = name}
end

---@class SetPlayerColorResult
---@field color Color

---@param s AutomatronState
---@param p OperationParams
---@return SetPlayerColorResult
operations.set_player_color = function(s, p)
  if not scopes.enabled("player") then error("player scope is disabled") end
  local function channel(key)
    local value = p[key]
    assert(type(value) == "number" and value >= 0 and value <= 255, key .. " must be a number between 0 and 255")
    return math.floor(value + 0.5)
  end
  local color = {r = channel("r"), g = channel("g"), b = channel("b")}
  agent.nameplate(s).color = color
  agent.apply_nameplate(s)
  agent.refresh_chart_tag(s)
  return {color = color}
end

return {
  operations = operations,
}
