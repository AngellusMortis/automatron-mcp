local M = {operations = {}}

local function safe(fn)
  local ok, value = pcall(fn)
  if ok then return value end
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

M.operations.world = function()
  local surfaces, players, forces = {}, {}, {}
  for _, surface in pairs(game.surfaces) do
    surfaces[#surfaces + 1] = {name = surface.name, index = surface.index,
      platform = surface.platform ~= nil,
      sandbox = surface.name:find("bpsb", 1, true) ~= nil}
  end
  for _, p in pairs(game.players) do
    players[#players + 1] = {name = p.name, index = p.index, connected = p.connected,
      surface = p.surface.name, position = p.position}
  end
  for _, force in pairs(game.forces) do forces[#forces + 1] = force.name end
  return {surfaces = surfaces, players = players, forces = forces,
          game_speed = game.speed, tick = game.tick}
end

M.operations.observe = function(s, p)
  local surface = M.surface(s, p)
  local filter = {area = p.area, position = not p.area and
      (p.position or (s.agent and s.agent.position) or {0, 0}) or nil,
    radius = not p.area and (p.radius or 32) or nil, name = p.names, type = p.types,
    force = p.force}
  local entities = surface.find_entities_filtered(filter)
  -- EntitySearchFilters has no status field, so filter by status here,
  -- before pagination, so total counts only matching entities.
  if p.statuses then
    local wanted = {}
    for _, name in ipairs(p.statuses) do
      local value = defines.entity_status[name]
      assert(value ~= nil, "Unknown entity status: " .. name)
      wanted[value] = true
    end
    local kept = {}
    for _, e in ipairs(entities) do
      if e.status ~= nil and wanted[e.status] then kept[#kept + 1] = e end
    end
    entities = kept
  end
  table.sort(entities, function(a, b)
    if a.position.y ~= b.position.y then return a.position.y < b.position.y end
    if a.position.x ~= b.position.x then return a.position.x < b.position.x end
    return (a.unit_number or 0) < (b.unit_number or 0)
  end)
  local offset, limit = p.offset or 0, math.min(p.limit or 100, 1000)
  assert(offset >= 0 and limit > 0, "Invalid pagination")
  local result = {}
  for i = offset + 1, math.min(offset + limit, #entities) do
    result[#result + 1] = M.entity(entities[i], p.detailed, s)
  end
  return {surface = surface.name, entities = result, total = #entities,
    next_offset = offset + limit < #entities and offset + limit or nil}
end

M.operations.inspect_entity = function(s, p) return M.entity(M.target(s, p), true, s) end

M.operations.inspect_flow = function(s, p)
  local e = M.target(s, p)
  -- A known unit is an identity, not a hint to return its replacement at the same tile.
  assert(not p.unit_number or p.unit_number == e.unit_number, "Flow target unit no longer matches")
  assert(not p.surface or p.surface == e.surface.name, "Flow target is on another surface")
  assert(not p.name or p.name == e.name, "Flow target name no longer matches")
  if p.unit_number and p.position then
    assert(e.surface.find_entity(e.name, p.position) == e, "Flow target position no longer matches")
  end
  local count = safe(function() return e.get_max_transport_line_index() end)
  local transport = {supported = count ~= nil, total = count or 0, lines = {}, truncated = false}
  if count then
    for i = 1, math.min(count, 32) do
      local line = e.get_transport_line(i)
      local contents = line.get_contents()
      local bounded = {}
      for j = 1, math.min(#contents, 64) do bounded[j] = contents[j] end
      local name
      for key, value in pairs(defines.transport_line) do if value == i then name = key break end end
      transport.lines[#transport.lines + 1] = {index = i, name = name, contents = bounded,
        contents_total = #contents, contents_truncated = #contents > 64}
    end
    transport.truncated = count > 32
  end
  local fluid_count = safe(function() return e.fluids_count end)
  local fluids = {supported = fluid_count ~= nil, total = fluid_count or 0, storages = {},
    truncated = (fluid_count or 0) > 32}
  for i = 1, math.min(fluid_count or 0, 32) do
    local filter = e.get_fluid_filter(i)
    local fluid = e.get_fluid(i)
    local connections = e.get_fluid_box_pipe_connections(i)
    local storage = {index = i, filter = filter and filter.name or nil, fluid = fluid,
      empty = fluid == nil, connections_supported = connections ~= nil, connections = {},
      connections_total = connections and #connections or 0,
      connections_truncated = connections and #connections > 32 or false}
    for j = 1, math.min(connections and #connections or 0, 32) do
      local c = connections[j]
      storage.connections[j] = {position = c.position, target_position = c.target_position,
        flow_direction = c.flow_direction, connection_type = c.connection_type,
        connected = c.target ~= nil, target = c.target and M.entity(c.target, false, s) or nil,
        target_fluidbox_index = c.target_fluidbox_index,
        target_pipe_connection_index = c.target_pipe_connection_index}
    end
    fluids.storages[#fluids.storages + 1] = storage
  end
  local underground = {supported = e.type == "underground-belt"}
  if underground.supported then
    local partner = e.underground_belt_neighbour
    underground.type = e.belt_to_ground_type
    underground.paired = partner ~= nil
    underground.partner = partner and M.entity(partner, false, s) or nil
  end
  return {tick = game.tick, entity = M.entity(e, false), transport = transport, fluids = fluids,
    underground = underground}
end

M.operations.prototypes = function(_, p)
  local group = p.kind or "entity"
  local source = assert(prototypes[group], "Unknown prototype kind")
  local names = {}
  ---@diagnostic disable-next-line: param-type-mismatch
  for name in pairs(source) do
    if not p.query or name:find(p.query, 1, true) then names[#names + 1] = name end
  end
  table.sort(names)
  local result, offset, limit = {}, p.offset or 0, math.min(p.limit or 100, 1000)
  for i = offset + 1, math.min(offset + limit, #names) do
    ---@diagnostic disable-next-line: undefined-field
    local proto = source[names[i]]
    ---@diagnostic disable-next-line: need-check-nil
    result[#result + 1] = {name = names[i], type = safe(function() return proto.type end),
      ---@diagnostic disable-next-line: need-check-nil
      collision_box = safe(function() return proto.collision_box end)}
  end
  return {prototypes = result, total = #names,
    next_offset = offset + limit < #names and offset + limit or nil}
end

M.operations.recipes = function(s, p)
  local force = game.forces[p.force or (s.agent and s.agent.force.name) or "player"]
  local results = {}
  for name, recipe in pairs(force.recipes) do
    if (not p.query or name:find(p.query, 1, true)) and (p.include_locked or recipe.enabled) then
      results[#results + 1] = {name = name, enabled = recipe.enabled,
        categories = recipe.categories, energy = recipe.energy,
        ingredients = recipe.ingredients, products = recipe.products}
    end
  end
  table.sort(results, function(a, b) return a.name < b.name end)
  local out, offset, limit = {}, p.offset or 0, math.min(p.limit or 50, 500)
  for i = offset + 1, math.min(offset + limit, #results) do out[#out + 1] = results[i] end
  return {recipes = out, total = #results,
    next_offset = offset + limit < #results and offset + limit or nil}
end

M.operations.research = function(s, p)
  local force = game.forces[p.force or (s.agent and s.agent.force.name) or "player"]
  if p.start then assert(force.add_research(p.start), "Research could not be queued") end
  local available = {}
  for name, tech in pairs(force.technologies) do
    if tech.enabled and not tech.researched then
      local ready = true
      for _, prereq in pairs(tech.prerequisites) do if not prereq.researched then ready = false end end
      if ready then available[#available + 1] = name end
    end
  end
  table.sort(available)
  return {current = force.current_research and force.current_research.name or nil,
          progress = force.research_progress, available = available}
end

-- Flow statistics read: produced (input) and consumed (output) counts for
-- an item on the force, plus the current tick. The engine-side primitive
-- for rate-based production verification (KillM 0.1.12 by claudio_sbc).
M.operations.production_stats = function(s, p)
  assert(p.item, "item is required")
  local force = game.forces[p.force or (s.agent and s.agent.valid and s.agent.force.name) or "player"]
  -- 2.x statistics are per-surface; measure on the agent's surface by default.
  local surface_name = p.surface or (s.agent and s.agent.valid and s.agent.surface.name) or "nauvis"
  local stats = force.get_item_production_statistics(surface_name)
  return {
    item = p.item,
    surface = surface_name,
    produced = stats.get_input_count(p.item),
    consumed = stats.get_output_count(p.item),
    tick = game.tick,
  }
end

M.operations.trains = function(s, p)
  if p.manual_mode ~= nil or p.schedule or p.go_to_station then
    assert(p.train_id, "An explicit train_id is required when modifying a train")
  end
  local trains = game.train_manager.get_trains{force = p.force or "player", surface = p.surface}
  local out = {}
  for _, train in pairs(trains) do
    if not p.train_id or train.id == p.train_id then
      if p.manual_mode ~= nil then train.manual_mode = p.manual_mode end
      if p.schedule then train.schedule = p.schedule end
      if p.go_to_station then train.go_to_station(p.go_to_station) end
      local carriages = {}
      for _, carriage in pairs(train.carriages) do carriages[#carriages + 1] = M.entity(carriage, false, s) end
      out[#out + 1] = {id = train.id, state = train.state, manual_mode = train.manual_mode,
        speed = train.speed, schedule = train.schedule, group = train.group,
        station = train.station and train.station.backer_name or nil, carriages = carriages}
    end
  end
  return {trains = out}
end

return M
