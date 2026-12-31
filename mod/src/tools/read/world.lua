local world = require("lib.world")
local operations = {}
-- Sorted prototype names per kind, built once and reused across pages.
local prototype_names = {}

---@class WorldResult
---@field surfaces WorldSurfaceInfo[]
---@field players WorldPlayerInfo[]
---@field forces string[]
---@field game_speed number
---@field tick integer

---@class WorldSurfaceInfo
---@field name string
---@field index integer
---@field platform boolean
---@field sandbox boolean

---@class WorldPlayerInfo
---@field name string
---@field index integer
---@field connected boolean
---@field surface string
---@field position MapPosition

---@return WorldResult
operations.world = function()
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

---@class ObserveResult
---@field surface string
---@field entities WorldEntity[]
---@field total integer
---@field next_offset integer?

---@param s AutomatronState
---@param p OperationParams
---@return ObserveResult
operations.observe = function(s, p)
  local surface = world.surface(s, p)
  local filter = {area = p.area, position = not p.area and
      (p.position or (s.agent and s.agent.position) or {0, 0}) or nil,
    radius = not p.area and (p.radius or 32) or nil, name = p.names, type = p.types,
    force = p.force}
  -- Only marked_for_deconstruction can be a search filter, and it agrees
  -- with the status check, so use it and skip the status loop.
  if p.statuses and #p.statuses == 1 and p.statuses[1] == "marked_for_deconstruction" then
    filter.to_be_deconstructed = true
  end
  ---@diagnostic disable-next-line: param-type-mismatch -- p.area is the JSON left_top/right_bottom form
  ---@type LuaEntity[]
  local entities = surface.find_entities_filtered(filter)
  -- EntitySearchFilters has no status field, so filter by status here,
  -- before pagination, so total counts only matching entities.
  if p.statuses and not filter.to_be_deconstructed then
    local wanted = {}
    for _, name in ipairs(p.statuses) do
      local value = defines.entity_status[name]
      assert(value ~= nil, "Unknown entity status: " .. name)
      wanted[value] = true
    end
    ---@type LuaEntity[]
    local kept = {}
    for _, e in ipairs(entities) do
      local status = e.status
      if status ~= nil and wanted[status] then kept[#kept + 1] = e end
    end
    ---@type LuaEntity[]
    entities = kept
  end
  -- Read the sort fields once per entity into numbers; sorting the
  -- entities themselves re-reads them on every comparison.
  local n = #entities
  local ys, xs, units = {}, {}, {}
  local min_y, max_y, min_x, max_x = math.huge, -math.huge, math.huge, -math.huge
  for i = 1, n do
    local e = assert(entities[i])
    local pos = e.position
    local x, y = pos.x or 0, pos.y or 0
    ys[i], xs[i] = y, x
    units[i] = e.unit_number or 0
    min_y, max_y = math.min(min_y, y), math.max(max_y, y)
    min_x, max_x = math.min(min_x, x), math.max(max_x, x)
  end
  -- One number per entity that orders like (y, x, unit_number), exact
  -- while w * h * U < 2^53; past that bound fall back to sorting indexes.
  local max_unit = 0
  for i = 1, n do max_unit = math.max(max_unit, units[i]) end
  local w, h = math.floor((max_x - min_x) * 256) + 1, math.floor((max_y - min_y) * 256) + 1
  local U = max_unit + 1
  if w * h * U < 2 ^ 53 then
    local by_unit = {}
    for i = 1, n do by_unit[units[i]] = entities[i] end
    local keys = {}
    for i = 1, n do
      keys[i] = (((ys[i] - min_y) * 256 * w + (xs[i] - min_x) * 256) * U + units[i])
    end
    table.sort(keys)
    ---@type LuaEntity[]
    local sorted = {}
    for i = 1, n do sorted[i] = assert(by_unit[keys[i] % U]) end
    entities = sorted
  else
    ---@type integer[]
    local order = {}
    for i = 1, n do order[i] = i end
    table.sort(order, function(a, b)
      if ys[a] ~= ys[b] then return ys[a] < ys[b] end
      if xs[a] ~= xs[b] then return xs[a] < xs[b] end
      return units[a] < units[b]
    end)
    ---@type LuaEntity[]
    local reordered = {}
    for i = 1, n do
      local idx = order[i]
      ---@diagnostic disable-next-line: undefined-field
      reordered[i] = assert(entities[idx])
    end
    entities = reordered
  end
  local offset, limit = p.offset or 0, math.min(p.limit or 100, 1000)
  assert(offset >= 0 and limit > 0, "Invalid pagination")
  local result = {}
  for i = offset + 1, math.min(offset + limit, #entities) do
    ---@diagnostic disable-next-line: param-type-mismatch
    result[#result + 1] = world.entity(entities[i], p.detailed, s)
  end
  return {surface = surface.name, entities = result, total = #entities,
    next_offset = offset + limit < #entities and offset + limit or nil}
end

---@param s AutomatronState
---@param p OperationParams
---@return WorldEntity
operations.inspect_entity = function(s, p) return world.entity(world.target(s, p), true, s) end

---@class InspectFlowResult
---@field tick integer
---@field entity WorldEntity
---@field transport InspectFlowTransport
---@field fluids InspectFlowFluids
---@field underground InspectFlowUnderground

---@class InspectFlowTransport
---@field supported boolean
---@field total integer
---@field lines InspectFlowTransportLine[]
---@field truncated boolean

---@class InspectFlowTransportLine
---@field index integer
---@field name string?
---@field contents (ItemWithQualityCount)[]
---@field contents_total integer
---@field contents_truncated boolean

---@class InspectFlowFluids
---@field supported boolean
---@field total integer
---@field storages InspectFlowFluidStorage[]
---@field truncated boolean

---@class InspectFlowFluidStorage
---@field index integer
---@field filter string?
---@field fluid Fluid?
---@field empty boolean
---@field connections_supported boolean
---@field connections InspectFlowFluidConnection[]
---@field connections_total integer
---@field connections_truncated boolean

---@class InspectFlowFluidConnection
---@field position MapPosition
---@field target_position MapPosition
---@field flow_direction integer
---@field connection_type integer
---@field connected boolean
---@field target WorldEntity?
---@field target_fluidbox_index integer?
---@field target_pipe_connection_index integer?

---@class InspectFlowUnderground
---@field supported boolean
---@field type string?
---@field paired boolean?
---@field partner WorldEntity?

---@param s AutomatronState
---@param p OperationParams
---@return InspectFlowResult
operations.inspect_flow = function(s, p)
  local e = world.target(s, p)
  -- A known unit is an identity, not a hint to return its replacement at the same tile.
  assert(not p.unit_number or p.unit_number == e.unit_number, "Flow target unit no longer matches")
  assert(not p.surface or p.surface == e.surface.name, "Flow target is on another surface")
  assert(not p.name or p.name == e.name, "Flow target name no longer matches")
  if p.unit_number and p.position then
    assert(e.surface.find_entity(e.name, p.position) == e, "Flow target position no longer matches")
  end
  local count = world.safe(function() return e.get_max_transport_line_index() end)
  local transport = {supported = count ~= nil, total = count or 0, lines = {}, truncated = false}
  if count then
    for i = 1, math.min(count, 32) do
      ---@diagnostic disable-next-line: param-type-mismatch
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
  local fluid_count = world.safe(function() return e.fluids_count end)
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
      ---@diagnostic disable: need-check-nil
      local c = connections[j]
      storage.connections[j] = {position = c.position, target_position = c.target_position,
        flow_direction = c.flow_direction, connection_type = c.connection_type,
        connected = c.target ~= nil, target = c.target and world.entity(c.target, false, s) or nil,
        target_fluidbox_index = c.target_fluidbox_index,
        target_pipe_connection_index = c.target_pipe_connection_index}
      ---@diagnostic enable: need-check-nil
    end
    fluids.storages[#fluids.storages + 1] = storage
  end
  local underground = {supported = e.type == "underground-belt"}
  if underground.supported then
    local partner = e.underground_belt_neighbour
    underground.type = e.belt_to_ground_type
    underground.paired = partner ~= nil
    underground.partner = partner and world.entity(partner, false, s) or nil
  end
  return {tick = game.tick, entity = world.entity(e, false), transport = transport, fluids = fluids,
    underground = underground}
end

---@class PrototypesResult
---@field prototypes PrototypeEntry[]
---@field total integer
---@field next_offset integer?

---@class PrototypeEntry
---@field name string
---@field type string?
---@field collision_box SimpleBoundingBox?

---@param p OperationParams
---@return PrototypesResult
operations.prototypes = function(_, p)
  local group = p.kind or "entity"
  local source = assert(prototypes[group], "Unknown prototype kind")
  if not prototype_names[group] then
    local names = {}
    ---@diagnostic disable-next-line: param-type-mismatch
    for name in pairs(source) do names[#names + 1] = name end
    table.sort(names)
    prototype_names[group] = names
  end
  local names = {}
  for _, name in ipairs(prototype_names[group]) do
    if not p.query or name:find(p.query, 1, true) then names[#names + 1] = name end
  end
  local result, offset, limit = {}, p.offset or 0, math.min(p.limit or 100, 1000)
  for i = offset + 1, math.min(offset + limit, #names) do
    ---@diagnostic disable-next-line: undefined-field
    local proto = source[names[i]]
    ---@diagnostic disable-next-line: need-check-nil
    result[#result + 1] = {name = names[i], type = world.safe(function() return proto.type end),
      ---@diagnostic disable-next-line: need-check-nil
      collision_box = world.safe(function() return proto.collision_box end)}
  end
  return {prototypes = result, total = #names,
    next_offset = offset + limit < #names and offset + limit or nil}
end

---@class RecipesResult
---@field recipes RecipeEntry[]
---@field total integer
---@field next_offset integer?

---@class RecipeEntry
---@field name string
---@field enabled boolean
---@field categories string[]
---@field energy number
---@field ingredients (Ingredient)[]
---@field products (Product)[]

---@param s AutomatronState
---@param p OperationParams
---@return RecipesResult
operations.recipes = function(s, p)
  local force = game.forces[p.force or (s.agent and s.agent.force.name) or "player"]
  local names = {}
  for name, recipe in pairs(force.recipes) do
    if (not p.query or name:find(p.query, 1, true)) and (p.include_locked or recipe.enabled) then
      names[#names + 1] = name
    end
  end
  table.sort(names)
  local out, offset, limit = {}, p.offset or 0, math.min(p.limit or 50, 500)
  for i = offset + 1, math.min(offset + limit, #names) do
    ---@diagnostic disable-next-line: undefined-field
    local recipe = force.recipes[names[i]]
    out[#out + 1] = {name = names[i], enabled = recipe.enabled,
      categories = recipe.categories, energy = recipe.energy,
      ingredients = recipe.ingredients, products = recipe.products}
  end
  return {recipes = out, total = #names,
    next_offset = offset + limit < #names and offset + limit or nil}
end

return {
  operations = operations,
}
