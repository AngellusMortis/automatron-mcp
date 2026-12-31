
---@class WorldEntity
---@field name string
---@field type string
---@field unit_number uint64?
---@field position MapPosition
---@field surface string
---@field force string?
---@field direction defines.direction?
---@field quality string
---@field status integer?
---@field ghost_name string?
---@field amount number?
---@field station_name string?
---@field health number?
---@field recipe string?
---@field fluids table<string, FluidAmount>?
---@field electric_network_id integer?
---@field energy number?
---@field inventories WorldInventorySlot[]?
---@field rail_connections WorldRailConnection[]?

---@class WorldInventorySlot
---@field name string
---@field index integer
---@field aliases string[]
---@field slots integer
---@field contents (ItemWithQualityCount)[]

---@class WorldRailConnection
---@field unit_number integer?
---@field name string
---@field position MapPosition
---@field rail_direction integer
---@field rail_connection_direction integer

---@param fn fun(): any
---@return any
local function try(fn)
  local ok, value = pcall(fn)
  if ok then return value end
end

---@param fn fun(): any
---@return any
local function safe(fn)
  return try(fn)
end

-- Whether get_recipe / get_connected_rail can be called, probed once
-- per entity type so the pcall is paid only on first sight.
---@type table<string, boolean>
local recipe_capable = {}
---@type table<string, boolean>
local rail_capable = {}

---@param e LuaEntity
---@return boolean
local function has_recipe(e)
  local capable = recipe_capable[e.type]
  if capable == nil then
    capable = pcall(function() return e.get_recipe() end)
    recipe_capable[e.type] = capable
  end
  return capable
end

---@param e LuaEntity
---@return boolean
local function has_rail(e)
  local capable = rail_capable[e.type]
  if capable == nil then
    capable = pcall(function()
      return e.get_connected_rail {
        rail_direction = defines.rail_direction.front,
        rail_connection_direction = defines.rail_connection_direction.straight
      }
    end)
    rail_capable[e.type] = capable
  end
  return capable
end


-- Inventory IDs are shared across prototype types. Describe the engine's enum
-- instead of pretending whichever name pairs() yielded first is the unique role.
-- Build this immutable lookup lazily; a detailed area scan reuses it for every entity.
---@type table<integer, InventorySlotInfo>|nil
local inventory_slots
---@class InventorySlotInfo
---@field index integer
---@field name string
---@field aliases string[]

local function slots()
  if inventory_slots then return inventory_slots end
  local grouped = {}
  for name, id in pairs(defines.inventory) do
    local slot = grouped[id] or {index = id, name = name, aliases = {}}
    grouped[id] = slot
    slot.aliases[#slot.aliases + 1] = name
  end
  inventory_slots = {}
  for _, slot in pairs(grouped) do
    table.sort(slot.aliases)
    inventory_slots[#inventory_slots + 1] = slot
  end
  table.sort(inventory_slots, function(a, b) return a.index < b.index end)
  return inventory_slots
end

---@param e LuaEntity
---@param detailed boolean?
---@param compact boolean?
---@return WorldEntity
local function entity(e, detailed, compact)
  local data = {name = e.name, type = e.type, unit_number = e.unit_number,
                position = e.position, force = e.force.name}
  -- Compact records (observe) omit what the result repeats or the
  -- default: surface is top-level, and an absent direction means north.
  if compact then
    if e.direction ~= defines.direction.north then data.direction = e.direction end
    if e.quality.name ~= "normal" then data.quality = e.quality.name end
  else
    data.surface = e.surface.name
    data.direction = e.direction
    data.quality = e.quality.name
  end
  data.status = try(function() return e.status end)
  if e.type == "entity-ghost" then data.ghost_name = e.ghost_name end
  if e.type == "resource" then data.amount = e.amount end
  if e.type == "train-stop" then data.station_name = e.backer_name end
  if detailed then
    data.health = try(function() return e.health end)
    if has_recipe(e) then
      data.recipe = try(function() local r = e.get_recipe() return r and r.name end)
    end
    data.fluids = try(function() return e.get_fluid_contents() end)
    data.electric_network_id = try(function() return e.electric_network_id end)
    data.energy = try(function() return e.energy end)
    data.inventories = {}
    ---@diagnostic disable-next-line: param-type-mismatch
    for _, slot in ipairs(slots()) do
      ---@diagnostic disable-next-line: param-type-mismatch
      local inv = e.get_inventory(slot.index)
      if inv then data.inventories[#data.inventories + 1] = {
        name = slot.name, index = slot.index, aliases = slot.aliases,
        slots = #inv, contents = inv.get_contents()
      } end
    end
    if has_rail(e) then
      data.rail_connections = try(function()
        local result = {}
        for _, direction in pairs(defines.rail_direction) do
          for _, connection in pairs(defines.rail_connection_direction) do
            if connection ~= defines.rail_connection_direction.none then
              local other = e.get_connected_rail{
                rail_direction = direction, rail_connection_direction = connection
              }
              if other then result[#result + 1] = {unit_number = other.unit_number,
                name = other.name, position = other.position, rail_direction = direction,
                rail_connection_direction = connection} end
            end
          end
        end
        return result
      end)
    end
  end
  return data
end

---@param s AutomatronState
---@param p OperationParams
---@return LuaSurface
local function surface(s, p)
  local found = game.surfaces[p.surface or (s.agent and s.agent.surface.name) or "nauvis"]
  ---@diagnostic disable-next-line: unnecessary-assert, redundant-return-value
  return assert(found, "Unknown surface")
end

---@param unit_number uint64
---@return LuaEntity?
local function by_unit_number(unit_number)
  local found_entity = game.get_entity_by_unit_number(unit_number)
  if found_entity then return found_entity end
  -- Proxies without the get-by-unit-number flag are never found above,
  -- so fall back to a surface scan matching on unit_number.
  for _, surf in pairs(game.surfaces) do
    for _, candidate in pairs(surf.find_entities_filtered{}) do
      if candidate.unit_number == unit_number then return candidate end
    end
  end
  return nil
end

---@param s AutomatronState
---@param p OperationParams
---@return LuaEntity
local function target(s, p)
  if p.unit_number then
    local found_entity = by_unit_number(p.unit_number)
    if found_entity then return found_entity end
    error("Unit no longer exists: " .. tostring(p.unit_number))
  end
  ---@diagnostic disable-next-line: unnecessary-assert
  assert(p.name and p.position, "unit_number or name/position is required")
  ---@diagnostic disable-next-line: param-type-mismatch
  ---@diagnostic disable-next-line: redundant-return-value
  return assert(surface(s, p).find_entity(p.name, p.position), "Entity no longer exists")
end

return {
  safe = safe,
  entity = entity,
  surface = surface,
  target = target,
  by_unit_number = by_unit_number,
}
