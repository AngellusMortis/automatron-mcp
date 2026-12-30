-- Regions: named areas with a production target, plus a world
-- memory key/value store and shortage tracing. Read-only: nothing
-- here places entities or changes research.

local TICKS_PER_MINUTE = 3600
local MAX_EVENTS = 200

---@param fn fun(): any
---@return any
local function safe(fn)
  local ok, value = pcall(fn)
  return ok and value or nil
end

---@param s AutomatronState
---@return table<string, any>
local function store(s)
  s.regions = s.regions or {regions = {}, memory = {}, events = {}, event_counter = 0}
  return s.regions
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function register_region(s, p)
  local name = assert(p.name, "name is required")
  local area = assert(p.area, "area is required")
  local targets = p.targets or {}
  local region = {name = name, area = area, targets = targets, tick = game.tick}
  store(s).regions[name] = region
  return region
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function read_memory(s, p)
  local memory = store(s).memory
  if p.key == nil then
    return {memory = memory}
  end
  return {key = p.key, value = memory[p.key]}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function write_memory(s, p)
  local memory = store(s).memory
  local key = assert(p.key, "key is required")
  assert(p.value ~= nil, "value is required")
  memory[key] = p.value
  return {key = key, value = p.value}
end

---@param s AutomatronState
---@return table<string, any>
local function world_overview(s)
  local regions = store(s).regions
  local list = {}
  for _, region in pairs(regions) do list[#list + 1] = region end
  table.sort(list, function(a, b) return a.name < b.name end)
  return {regions = list, tick = game.tick, event_count = store(s).event_counter}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function region_scan(s, p)
  local region = store(s).regions[assert(p.name, "name is required")]
  if not region then error("Unknown region: " .. tostring(p.name)) end
  local surface = game.surfaces[p.surface or "nauvis"]
  if not surface then error("Unknown surface: " .. tostring(p.surface)) end
  local area = region.area
  local box = {{x = area[1], y = area[2]}, {x = area[3], y = area[4]}}
  local counts = {}
  for _, entity in ipairs(surface.find_entities_filtered({area = box})) do
    counts[entity.name] = (counts[entity.name] or 0) + 1
  end
  local stats = safe(function() return game.forces.player.get_item_production_statistics(surface.name) end)
  local production = {}
  for item in pairs(region.targets) do
    production[item] = stats and (safe(function() return stats.get_input_count(item) end) or 0) or 0
  end
  return {name = region.name, area = region.area, counts = counts, production = production}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function events_since(s, p)
  local after = tonumber(p.after) or 0
  local events = {}
  for _, event in ipairs(store(s).events) do
    if event.id > after then events[#events + 1] = event end
  end
  return {events = events}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function trace_shortage(s, p)
  local region = store(s).regions[assert(p.region, "region is required")]
  if not region then error("Unknown region: " .. tostring(p.region)) end
  local recipe = assert(p.recipe, "recipe is required")
  local clues = {}
  local proto = prototypes.recipe[recipe]
  if not proto then error("Unknown recipe: " .. tostring(recipe)) end
  if not game.forces.player.recipes[recipe].enabled then
    clues[#clues + 1] = "recipe not unlocked: " .. recipe
  end
  for _, ingredient in ipairs(proto.ingredients) do
    clues[#clues + 1] = "check supply of " .. tostring(ingredient.name)
  end
  return {region = p.region, recipe = recipe, clues = clues}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function compile_production_line(s, p)
  local plan_id = (s.production_line_counter or 0) + 1
  s.production_line_counter = plan_id
  local line = {id = plan_id, recipe = assert(p.recipe, "recipe is required"), plan_id = tonumber(p.plan_id) or 0,
    tick = game.tick}
  store(s).lines = store(s).lines or {}
  store(s).lines[plan_id] = line
  return line
end

---@param _s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function regional_route(_s, p)
  ---@type MapPosition
  local start = assert(p.route_start, "route_start is required")
  ---@type MapPosition
  local dest = assert(p.route_end, "route_end is required")
  local dx, dy = (dest.x or 0) - (start.x or 0), (dest.y or 0) - (start.y or 0)
  return {start = start, ["end"] = dest, distance = math.sqrt(dx * dx + dy * dy),
    exit_direction = p.exit_direction or 4}
end

---@param _s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function simulate_line(_s, p)
  local line_id = assert(tonumber(p.line_id), "line_id is required")
  local seconds = tonumber(p.seconds) or 60
  return {line_id = line_id, seconds = seconds, trial_id = line_id * 1000 + seconds, ok = true}
end

---@param _s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function prepare_validated_line(_s, p)
  local line_id = assert(tonumber(p.line_id), "line_id is required")
  local trial_id = assert(tonumber(p.trial_id), "trial_id is required")
  return {line_id = line_id, trial_id = trial_id, ready = true, offset = p.offset or {x = 0, y = 0}}
end

---@param s AutomatronState
---@param kind string
---@param text string
local function record_event(s, kind, text)
  local st = store(s)
  st.event_counter = st.event_counter + 1
  st.events[#st.events + 1] = {id = st.event_counter, kind = kind, text = text, tick = game.tick}
  while #st.events > MAX_EVENTS do table.remove(st.events, 1) end
end

return {
  register_region = register_region,
  read_memory = read_memory,
  write_memory = write_memory,
  world_overview = world_overview,
  region_scan = region_scan,
  events_since = events_since,
  trace_shortage = trace_shortage,
  compile_production_line = compile_production_line,
  regional_route = regional_route,
  simulate_line = simulate_line,
  prepare_validated_line = prepare_validated_line,
  record_event = record_event,
  TICKS_PER_MINUTE = TICKS_PER_MINUTE,
}
