local M = {}

local function safe(fn)
  local ok, value = pcall(fn)
  if ok then return value end
end

function M.safe(fn)
  return safe(fn)
end

function M.remember(s, e)
  if e.unit_number then
    s.entity_refs = s.entity_refs or {}
    s.entity_refs[e.unit_number] = e
  end
  return e
end

-- Inventory IDs are shared across prototype types. Describe the engine's enum
-- instead of pretending whichever name pairs() yielded first is the unique role.
-- Build this immutable lookup lazily; a detailed area scan reuses it for every entity.
---@type table<integer, {index: integer, name: string, aliases: string[]}>|nil
local inventory_slots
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

function M.entity(e, detailed, s)
  if s then M.remember(s, e) end
  local data = {name = e.name, type = e.type, unit_number = e.unit_number,
                position = e.position, surface = e.surface.name, force = e.force.name,
                direction = e.direction, quality = e.quality.name}
  data.status = safe(function() return e.status end)
  if e.type == "entity-ghost" then data.ghost_name = e.ghost_name end
  if e.type == "resource" then data.amount = e.amount end
  if e.type == "train-stop" then data.station_name = e.backer_name end
  if detailed then
    data.health = safe(function() return e.health end)
    data.recipe = safe(function() local r = e.get_recipe() return r and r.name end)
    data.fluids = safe(function() return e.get_fluid_contents() end)
    data.electric_network_id = safe(function() return e.electric_network_id end)
    data.energy = safe(function() return e.energy end)
    data.inventories = {}
    ---@diagnostic disable-next-line: param-type-mismatch
    for _, slot in ipairs(slots()) do
      local inv = safe(function() return e.get_inventory(slot.index) end)
      if inv then data.inventories[#data.inventories + 1] = {
        name = slot.name, index = slot.index, aliases = slot.aliases,
        slots = #inv, contents = inv.get_contents()
      } end
    end
    data.rail_connections = safe(function()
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

function M.surface(s, p)
  local surface = game.surfaces[p.surface or (s.agent and s.agent.surface.name) or "nauvis"]
  ---@diagnostic disable-next-line: unnecessary-assert
  return assert(surface, "Unknown surface")
end

function M.target(s, p)
  if p.unit_number then
    local known = s.entity_refs and s.entity_refs[p.unit_number]
    if known and known.valid then return known end
    local entity = game.get_entity_by_unit_number(p.unit_number)
    if entity then return M.remember(s, entity) end
  end
  ---@diagnostic disable-next-line: unnecessary-assert
  assert(p.name and p.position, "unit_number or name/position is required")
  return M.remember(s, assert(M.surface(s, p).find_entity(p.name, p.position), "Entity no longer exists"))
end

return M
