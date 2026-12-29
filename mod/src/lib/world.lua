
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

---@param s AutomatronState
---@param e LuaEntity
---@return LuaEntity
local function remember(s, e)
  if e.unit_number then
    s.entity_refs = s.entity_refs or {}
    s.entity_refs[e.unit_number] = e
  end
  return e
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
---@param s AutomatronState?
---@return WorldEntity
local function entity(e, detailed, s)
  if s then remember(s, e) end
  local data = {name = e.name, type = e.type, unit_number = e.unit_number,
                position = e.position, surface = e.surface.name, force = e.force.name,
                direction = e.direction, quality = e.quality.name}
  data.status = try(function() return e.status end)
  if e.type == "entity-ghost" then data.ghost_name = e.ghost_name end
  if e.type == "resource" then data.amount = e.amount end
  if e.type == "train-stop" then data.station_name = e.backer_name end
  if detailed then
    data.health = try(function() return e.health end)
    data.recipe = try(function() local r = e.get_recipe() return r and r.name end)
    data.fluids = try(function() return e.get_fluid_contents() end)
    data.electric_network_id = try(function() return e.electric_network_id end)
    data.energy = try(function() return e.energy end)
    data.inventories = {}
    ---@diagnostic disable-next-line: param-type-mismatch
    for _, slot in ipairs(slots()) do
      ---@diagnostic disable-next-line: param-type-mismatch
      local inv = try(function() return e.get_inventory(slot.index) end)
      if inv then data.inventories[#data.inventories + 1] = {
        name = slot.name, index = slot.index, aliases = slot.aliases,
        slots = #inv, contents = inv.get_contents()
      } end
    end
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

---@param s AutomatronState
---@param p OperationParams
---@return LuaEntity
local function target(s, p)
  if p.unit_number then
    local known = s.entity_refs and s.entity_refs[p.unit_number]
    if known and known.valid then return known end
    local found_entity = game.get_entity_by_unit_number(p.unit_number)
    if found_entity then return remember(s, found_entity) end
  end
  ---@diagnostic disable-next-line: unnecessary-assert
  assert(p.name and p.position, "unit_number or name/position is required")
  ---@diagnostic disable-next-line: param-type-mismatch
  return remember(s, assert(surface(s, p).find_entity(p.name, p.position), "Entity no longer exists"))
end

return {
  safe = safe,
  remember = remember,
  entity = entity,
  surface = surface,
  target = target,
}
