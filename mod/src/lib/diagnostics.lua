local gps = require("lib.gps")

local KW_PER_JOULE_PER_TICK = 60 / 1000
local DEFAULT_LIMIT = 20
local MAX_LIMIT = 100
local MAX_RADIUS = 1000

---@param fn fun(): any
---@return any
local function safe(fn)
  local ok, value = pcall(fn)
  return ok and value or nil
end

---@param v number
---@return number
local function round1(v) return math.floor(v * 10 + 0.5) / 10 end

---@param v number
---@return number
local function round2(v) return math.floor(v * 100 + 0.5) / 100 end

---@param p OperationParams
---@return integer
local function limit_of(p)
  local limit = tonumber(p.limit) or DEFAULT_LIMIT
  return math.max(1, math.min(MAX_LIMIT, math.floor(limit)))
end

---@param p OperationParams
---@return number
local function radius_of(p)
  local radius = tonumber(p.radius) or 64
  return math.max(1, math.min(MAX_RADIUS, radius))
end

---@param p OperationParams
---@param s AutomatronState
---@return LuaSurface, string, MapPosition
local function resolve(p, s)
  local surface = game.surfaces[p.surface or "nauvis"]
  if not surface then error("Unknown surface: " .. tostring(p.surface)) end
  local center = p.position or (s.agent and s.agent.valid and s.agent.position) or {x = 0, y = 0}
  return surface, surface.name, {x = center.x or 0, y = center.y or 0}
end

---@param a MapPosition
---@param b MapPosition
---@return number
local function distance(a, b)
  local dx, dy = (a.x or 0) - (b.x or 0), (a.y or 0) - (b.y or 0)
  return math.sqrt(dx * dx + dy * dy)
end

---@param dx number
---@param dy number
---@return string
local function compass(dx, dy)
  if dx == 0 and dy == 0 then return "here" end
  local angle = math.deg(math.atan2(-dy, dx))
  local names = {"east", "north-east", "north", "north-west", "west", "south-west", "south", "south-east"}
  return names[math.floor(((angle + 22.5) % 360) / 45) + 1] or "east"
end

---@param center MapPosition
---@param position MapPosition
---@return table<string, any>
local function located(center, position)
  local dx, dy = (position.x or 0) - (center.x or 0), (position.y or 0) - (center.y or 0)
  local entry = gps.with_gps(position)
  entry.distance = round2(math.sqrt(dx * dx + dy * dy))
  entry.direction = compass(dx, dy)
  return entry
end

---@param stats LuaFlowStatistics?
---@param window_index defines.flow_precision_index
---@param cap integer
---@return table<string, any>
local function network_flows(stats, window_index, cap)
  local result = {produced_kw = 0, consumed_kw = 0, top_producers = {}, top_consumers = {}}
  if not stats then return result end
  local function collect(counts, category, field, total_field)
    local rows = {}
    if counts then
      for name in pairs(counts) do
        local kw = round1((safe(function()
          return stats.get_flow_count({name = name, category = category, precision_index = window_index})
        end) or 0) * KW_PER_JOULE_PER_TICK)
        if kw > 0 then rows[#rows + 1] = {name = name, kw = kw} end
      end
    end
    table.sort(rows, function(a, b)
      if a.kw ~= b.kw then return a.kw > b.kw end
      return a.name < b.name
    end)
    while #rows > cap do table.remove(rows) end
    result[field] = rows
    local total = 0
    for _, row in ipairs(rows) do total = total + row.kw end
    result[total_field] = round1(total)
  end
  collect(stats.output_counts, "output", "top_producers", "produced_kw")
  collect(stats.input_counts, "input", "top_consumers", "consumed_kw")
  return result
end

-- electric entity prototype names, cached: prototypes do not change
-- while a Lua state lives, and the pass below needs only these names
local electric_names
local function electric_entity_names()
  if electric_names then return electric_names end
  electric_names = {}
  for _, proto in pairs(prototypes.entity) do
    if proto.electric_energy_source_prototype then
      electric_names[#electric_names + 1] = proto.name
    end
  end
  table.sort(electric_names)
  return electric_names
end

---@param surface LuaSurface
---@param limit integer
---@return table<string, any>[]
---@return table<string, any>[]
local function power_scan(surface, limit)
  local by_id = {}
  for _, pole in ipairs(surface.find_entities_filtered{type = "electric-pole"}) do
    if pole.electric_network_id and not by_id[pole.electric_network_id] then
      by_id[pole.electric_network_id] = pole
    end
  end
  -- one pass over electric entities only: status and network id are
  -- read off each entity, not filtered (search filters ignore them)
  local accs, starved_counts, starved = {}, {}, {}
  for _, e in ipairs(surface.find_entities_filtered{
    force = "player", name = electric_entity_names()}) do
    local id = e.electric_network_id
    if id then
      if e.type == "accumulator" then
        local a = accs[id] or {count = 0, energy = 0.0, buffer = 0.0}
        a.count = a.count + 1
        a.energy = a.energy + (e.energy or 0)
        a.buffer = a.buffer + (e.electric_buffer_size or 0)
        accs[id] = a
      end
      if e.status == defines.entity_status.no_power
        or e.status == defines.entity_status.low_power then
        local c = starved_counts[id] or {no_power = 0, low_power = 0}
        if e.status == defines.entity_status.no_power then
          c.no_power = c.no_power + 1
        else
          c.low_power = c.low_power + 1
        end
        starved_counts[id] = c
        if #starved < limit then
          starved[#starved + 1] = {
            name = e.name, type = e.type, unit_number = e.unit_number,
            position = gps.with_gps(e.position),
            status = e.status == defines.entity_status.no_power and "no_power" or "low_power"}
        end
      end
    end
  end
  local out = {}
  for id, pole in pairs(by_id) do
    local stats = pole.electric_network_statistics
    local flows = network_flows(stats, defines.flow_precision_index.five_seconds, DEFAULT_LIMIT)
    local a = accs[id]
    local c = starved_counts[id] or {no_power = 0, low_power = 0}
    out[#out + 1] = {
      id = id, produced_kw = flows.produced_kw, consumed_kw = flows.consumed_kw,
      top_producers = flows.top_producers, top_consumers = flows.top_consumers,
      accumulator_count = a and a.count or 0,
      accumulator_charge = a and a.buffer > 0 and round2(a.energy / a.buffer) or nil,
      starved = {no_power = c.no_power, low_power = c.low_power},
      starved_total = c.no_power + c.low_power,
    }
  end
  table.sort(out, function(a, b)
    if a.starved_total ~= b.starved_total then return a.starved_total > b.starved_total end
    local ca, cb = a.accumulator_charge, b.accumulator_charge
    if ca ~= cb then
      if ca == nil then return false end
      if cb == nil then return true end
      return ca < cb
    end
    return a.id < b.id
  end)
  table.sort(starved, function(a, b)
    if a.status ~= b.status then return a.status == "no_power" end
    return (a.unit_number or 0) < (b.unit_number or 0)
  end)
  return out, starved
end

---@param surface LuaSurface
---@return table<string, any>[]
local function electric_networks(surface)
  local out = power_scan(surface, 0)
  return out
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function inspect_power(s, p)
  local surface, surface_name = resolve(p, s)
  local networks, starved = power_scan(surface, limit_of(p))
  table.sort(starved, function(a, b)
    if a.status ~= b.status then return a.status == "no_power" end
    return (a.unit_number or 0) < (b.unit_number or 0)
  end)
  local total = {produced_kw = 0, consumed_kw = 0}
  for _, net in ipairs(networks) do
    total.produced_kw = total.produced_kw + net.produced_kw
    total.consumed_kw = total.consumed_kw + net.consumed_kw
  end
  return {surface = surface_name, tick = game.tick, networks = networks,
    starved = starved, total_produced_kw = round1(total.produced_kw),
    total_consumed_kw = round1(total.consumed_kw)}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function inspect_threats(s, p)
  local surface, surface_name, center = resolve(p, s)
  local radius, limit = radius_of(p), limit_of(p)
  local enemy_forces = {}
  for _, force in pairs(game.forces) do
    if force.name ~= "player" and game.forces.player.is_enemy(force) then
      enemy_forces[#enemy_forces + 1] = force.name
    end
  end
  local counts, nearest, total = {}, {}, 0
  local function add(name, kind, position)
    total = total + 1
    counts[name] = (counts[name] or 0) + 1
    local entry = located(center, position)
    entry.name = name
    entry.type = kind
    if kind == "unit-spawner" then
      entry.pollution = round2(safe(function() return surface.get_pollution(position) end) or 0)
    end
    entry._d = entry.distance
    nearest[#nearest + 1] = entry
  end
  for _, force_name in ipairs(enemy_forces) do
    for _, e in ipairs(surface.find_entities_filtered{
      force = force_name, type = {"unit-spawner", "turret"}, position = center, radius = radius}) do
      add(e.name, e.type, e.position)
    end
  end
  local units = safe(function() return surface.get_segmented_units() end) or {}
  for _, unit in ipairs(units) do
    if unit.valid and unit.force and unit.force.name ~= "player" and game.forces.player.is_enemy(unit.force)
      and unit.segments and unit.segments[1] then
      local head = unit.segments[1]
      if distance(center, head.position) <= radius then add(head.name, head.type, head.position) end
    end
  end
  table.sort(nearest, function(a, b) return a._d < b._d end)
  while #nearest > limit do table.remove(nearest) end
  for _, entry in ipairs(nearest) do entry._d = nil end
  local by_name = {}
  for name in pairs(counts) do by_name[#by_name + 1] = {name = name, count = counts[name]} end
  table.sort(by_name, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return a.name < b.name
  end)
  local pollution_reaching = 0
  for _, entry in ipairs(nearest) do
    if entry.pollution then pollution_reaching = pollution_reaching + entry.pollution end
  end
  return {surface = surface_name, center = gps.with_gps(center), radius = radius, tick = game.tick,
    total = total, counts = by_name, nearest = nearest, pollution_reaching = round2(pollution_reaching)}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function inspect_pollution(s, p)
  local surface, surface_name, center = resolve(p, s)
  local radius, limit = radius_of(p), limit_of(p)
  -- Only chunk coordinates inside the radius can report pollution;
  -- iterating all loaded chunks to filter by distance costs the same
  -- however small the radius is.
  local chunks = {}
  local span = math.floor((radius + 32) / 32) + 1
  local chunk_x = math.floor((center.x or 0) / 32)
  local chunk_y = math.floor((center.y or 0) / 32)
  for cy = chunk_y - span, chunk_y + span do
    for cx = chunk_x - span, chunk_x + span do
      if surface.is_chunk_generated({x = cx, y = cy}) then
        local chunk_center = {x = cx * 32 + 16, y = cy * 32 + 16}
        if distance(center, chunk_center) <= radius + 32 then
          local pollution = safe(function() return surface.get_pollution(chunk_center) end) or 0
          if pollution > 0 then chunks[#chunks + 1] = {chunk = {x = cx, y = cy}, pollution = round2(pollution),
            position = gps.with_gps(chunk_center)} end
        end
      end
    end
  end
  table.sort(chunks, function(a, b) return a.pollution > b.pollution end)
  while #chunks > limit do table.remove(chunks) end
  local emissions_by_name = {}
  local polluters = {}
  for _, e in ipairs(surface.find_entities_filtered{
    force = "player", position = center, radius = radius, limit = 500}) do
    local total = emissions_by_name[e.name]
    if total == nil then
      local emissions = safe(function() return e.prototype.emissions_per_second end)
      total = 0
      if emissions then for _, amount in pairs(emissions) do total = total + amount end end
      emissions_by_name[e.name] = total
    end
    if total > 0 then
      polluters[#polluters + 1] = {name = e.name, type = e.type, emissions_per_second = total,
        position = gps.with_gps(e.position)}
    end
  end
  table.sort(polluters, function(a, b)
    if a.emissions_per_second ~= b.emissions_per_second then return a.emissions_per_second > b.emissions_per_second end
    return a.name < b.name
  end)
  while #polluters > limit do table.remove(polluters) end
  local smoke = surface.count_entities_filtered{type = "smoke-with-alpha", position = center, radius = radius}
  local spores = surface.count_entities_filtered{type = "spore", position = center, radius = radius}
  return {surface = surface_name, center = gps.with_gps(center), radius = radius, tick = game.tick,
    smoke = smoke, spores = spores, chunks = chunks, polluters = polluters}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function inspect_defenses(s, p)
  local surface, surface_name, center = resolve(p, s)
  local radius, limit = radius_of(p), limit_of(p)
  local defenses = {}
  for _, e in ipairs(surface.find_entities_filtered{
    force = "player", type = {"ammo-turret", "fluid-turret", "electric-turret", "laser-turret", "wall", "gate",
      "radar", "land-mine"}, position = center, radius = radius}) do
    local max_health, status = e.max_health or 0, e.status
    local entry = {name = e.name, type = e.type, unit_number = e.unit_number,
      position = gps.with_gps(e.position), health = round1(e.health or 0),
      max_health = round1(max_health)}
    local ammo = safe(function()
      local inv = e.get_inventory(defines.inventory.turret_ammo)
      return inv and inv.get_item_count() or nil end)
    if ammo ~= nil then entry.ammo = ammo end
    local fluid = {}
    for i = 1, e.fluids_count do
      local f = e.get_fluid(i)
      if f then fluid[f.name] = (fluid[f.name] or 0) + f.amount end
    end
    if next(fluid) then entry.fluid = fluid end
    if e.electric_network_id then entry.electric_network_id = e.electric_network_id end
    if status then entry.status = status end
    entry._severity = (max_health > 0 and (1 - entry.health / max_health) or 0)
      + (entry.ammo == 0 and 1 or 0) + (status == defines.entity_status.no_power and 1 or 0)
    defenses[#defenses + 1] = entry
  end
  table.sort(defenses, function(a, b)
    if a._severity ~= b._severity then return a._severity > b._severity end
    return (a.unit_number or 0) < (b.unit_number or 0)
  end)
  while #defenses > limit do table.remove(defenses) end
  for _, entry in ipairs(defenses) do entry._severity = nil end
  local counts = {}
  for _, type in ipairs({"ammo-turret", "fluid-turret", "electric-turret", "laser-turret", "wall", "gate",
    "radar", "land-mine"}) do
    counts[type] = surface.count_entities_filtered{
      force = "player", type = type, position = center, radius = radius}
  end
  return {surface = surface_name, center = gps.with_gps(center), radius = radius, tick = game.tick,
    counts = counts, defenses = defenses}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function logistic_networks(s, p)
  local _, surface_name = resolve(p, s)
  local limit = limit_of(p)
  local networks = {}
  for _, net in ipairs(game.forces.player.logistic_networks[surface_name] or {}) do
    local cells = net.cells
    local charging = 0
    for _, cell in ipairs(cells) do charging = charging + (cell.to_charge_robot_count or 0) end
    local stocks = {}
    for _, item in ipairs(net.get_contents()) do
      stocks[#stocks + 1] = {name = item.name, count = item.count}
    end
    table.sort(stocks, function(a, b) return a.count > b.count end)
    -- item_across must see every stock, not just the truncated top list.
    local all_stocks = stocks
    local top_stocks = {}
    for i = 1, math.min(limit, #stocks) do top_stocks[#top_stocks + 1] = stocks[i] end
    local owner = cells[1] and cells[1].owner
    networks[#networks + 1] = {
      id = net.network_id, roboports = #cells, charging = charging,
      logistic_robots = {available = net.available_logistic_robots, total = net.all_logistic_robots},
      construction_robots = {available = net.available_construction_robots, total = net.all_construction_robots},
      top_contents = top_stocks, position = owner and gps.with_gps(owner.position) or nil,
      _stocks = all_stocks,
    }
  end
  table.sort(networks, function(a, b)
    if a.logistic_robots.total ~= b.logistic_robots.total then
      return a.logistic_robots.total > b.logistic_robots.total
    end
    return a.id < b.id
  end)
  local item_across = {}
  if p.item then
    for _, net in ipairs(networks) do
      for _, stock in ipairs(net._stocks) do
        if stock.name == p.item then item_across[#item_across + 1] = {network = net.id, count = stock.count} end
      end
      net._stocks = nil
    end
  end
  return {surface = surface_name, tick = game.tick, networks = networks, item = p.item, item_across = item_across}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function inspect_transport(s, p)
  local surface, surface_name, center = resolve(p, s)
  local radius, limit = radius_of(p), limit_of(p)
  local stuck, inserters, belts, fluids = {}, {}, {}, {}
  for _, e in ipairs(surface.find_entities_filtered{
    force = "player", type = "inserter", position = center, radius = radius, limit = 500}) do
    local entry = {name = e.name, unit_number = e.unit_number, position = gps.with_gps(e.position),
      status = e.status,
      held = safe(function() return e.held_stack and e.held_stack.valid and e.held_stack.name or nil end)}
    if e.status == defines.entity_status.waiting_for_source_items
      or e.status == defines.entity_status.waiting_for_space_in_destination then
      stuck[#stuck + 1] = entry
    else
      inserters[#inserters + 1] = entry
    end
  end
  table.sort(stuck, function(a, b) return (a.unit_number or 0) < (b.unit_number or 0) end)
  while #stuck > limit do table.remove(stuck) end
  while #inserters > limit do table.remove(inserters) end
  for _, e in ipairs(surface.find_entities_filtered{
    force = "player", type = {"transport-belt", "underground-belt", "splitter"}, position = center,
    radius = radius, limit = 200}) do
    local total = 0
    for i = 1, e.get_max_transport_line_index() do
      ---@diagnostic disable-next-line: param-type-mismatch
      local line = e.get_transport_line(i)
      if line then for _, item in ipairs(line.get_contents()) do total = total + item.count end end
    end
    belts[#belts + 1] = {name = e.name, type = e.type, unit_number = e.unit_number,
      position = gps.with_gps(e.position), items = total}
  end
  table.sort(belts, function(a, b) return a.items > b.items end)
  while #belts > limit do table.remove(belts) end
  for _, e in ipairs(surface.find_entities_filtered{
    force = "player", type = {"pipe", "storage-tank", "fluid-turret"}, position = center, radius = radius,
    limit = 200}) do
    local contents = {}
    for i = 1, e.fluids_count do
      local f = e.get_fluid(i)
      if f then contents[f.name] = (contents[f.name] or 0) + f.amount end
    end
    if next(contents) then
      fluids[#fluids + 1] = {name = e.name, type = e.type, unit_number = e.unit_number,
        position = gps.with_gps(e.position), fluid = contents}
    end
  end
  return {surface = surface_name, center = gps.with_gps(center), radius = radius, tick = game.tick,
    stuck = stuck, inserters = inserters, belts = belts, fluids = fluids}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function inspect_resources(s, p)
  local surface, surface_name, center = resolve(p, s)
  local radius, limit = radius_of(p), limit_of(p)
  local patches = {}
  local fluid_by_name = {}
  for _, e in ipairs(surface.find_entities_filtered{
    type = "resource", position = center, radius = radius, limit = 500}) do
    local fluid = fluid_by_name[e.name]
    if fluid == nil then
      fluid = safe(function()
        local products = e.prototype.mineable_properties.products
        return products and products[1] and products[1].type == "fluid" or false end) or false
      fluid_by_name[e.name] = fluid
    end
    local entry = {name = e.name, amount = e.amount, position = gps.with_gps(e.position), fluid = fluid}
    if fluid then entry.wells = 1 else entry.tiles = 1 end
    patches[#patches + 1] = entry
  end
  -- Group by prototype into patches by proximity is overkill; report
  -- per-entity sorted worst-first by amount, then name.
  table.sort(patches, function(a, b)
    if a.amount ~= b.amount then return a.amount > b.amount end
    return a.name < b.name
  end)
  while #patches > limit do table.remove(patches) end
  return {surface = surface_name, center = gps.with_gps(center), radius = radius, tick = game.tick,
    patches = patches}
end

---@param _s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function list_trains(_s, p)
  local surface_name = p.surface or "nauvis"
  local trains = game.train_manager.get_trains({surface = surface_name})
  local result = {}
  for _, train in ipairs(trains) do
    if train.valid then
      local problems = {}
      if train.state == defines.train_state.wait_station then problems[#problems + 1] = "waiting" end
      if train.state == defines.train_state.no_path then problems[#problems + 1] = "no_path" end
      if train.state == defines.train_state.destination_full then problems[#problems + 1] = "destination_full" end
      local schedule = train.get_schedule()
      local records = safe(function() return train.schedule and train.schedule.records end)
      if not records or #records == 0 then
        problems[#problems + 1] = "no_schedule" end
      local wait_ticks = safe(function() return schedule and schedule.ticks_in_station or 0 end) or 0
      if wait_ticks > 3600 then problems[#problems + 1] = "long_wait" end
      result[#result + 1] = {id = train.id, state = train.state, problems = problems,
        wait_ticks = wait_ticks, manual_mode = train.manual_mode,
        station = train.station and train.station.backer_name or nil,
        _score = #problems * 1000 + math.min(wait_ticks, 1000)}
    end
  end
  table.sort(result, function(a, b) return a._score > b._score end)
  for _, entry in ipairs(result) do entry._score = nil end
  return {surface = surface_name, tick = game.tick, trains = result}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function inspect_area(s, p)
  local surface, surface_name, center = resolve(p, s)
  local radius, limit = radius_of(p), limit_of(p)
  local power = inspect_power(s, p)
  local entries = {}
  for _, e in ipairs(surface.find_entities_filtered{
    force = "player", position = center, radius = radius, limit = 500}) do
    if e.status and e.status ~= defines.entity_status.working then
      entries[#entries + 1] = {name = e.name, type = e.type, unit_number = e.unit_number,
        position = gps.with_gps(e.position), status = e.status}
    end
  end
  table.sort(entries, function(a, b) return (a.unit_number or 0) < (b.unit_number or 0) end)
  while #entries > limit do table.remove(entries) end
  return {surface = surface_name, center = gps.with_gps(center), radius = radius, tick = game.tick,
    problems = entries, power = power}
end

return {
  inspect_power = inspect_power,
  inspect_threats = inspect_threats,
  inspect_pollution = inspect_pollution,
  inspect_defenses = inspect_defenses,
  logistic_networks = logistic_networks,
  inspect_transport = inspect_transport,
  inspect_resources = inspect_resources,
  list_trains = list_trains,
  inspect_area = inspect_area,
  electric_networks = electric_networks,
  network_flows = network_flows,
}
