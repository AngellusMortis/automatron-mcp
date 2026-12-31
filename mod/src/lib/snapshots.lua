local MANUAL_CAP = 50
local AUTO_CAP = 200
local MAX_LABEL_LEN = 80
local TICKS_PER_MINUTE = 3600
local TOP_PRODUCED = 30

---@class SnapshotRecord
---@field id integer
---@field label string
---@field kind string
---@field tick integer
---@field config table<string, any>
---@field entities table<string, table<string, integer>>
---@field researched string[]
---@field produced table<string, table<string, number>>
---@field consumed table<string, table<string, number>>

---@param fn fun(): any
---@return any
local function safe(fn)
  local ok, value = pcall(fn)
  return ok and value or nil
end

---@param s AutomatronState
---@return table<string, SnapshotRecord[]>
local function store(s)
  s.snapshots = s.snapshots or {manual = {}, auto = {}}
  return s.snapshots
end

local function validate_label(label)
  label = tostring(label):match("^%s*(.-)%s*$") or ""
  if #label < 1 or #label > MAX_LABEL_LEN or label:find("[%c]") then
    error("label must be 1.." .. MAX_LABEL_LEN .. " printable characters")
  end
  return label
end

---@return table<string, any>
local function capture_config()
  return {
    speed = game.speed,
    tick_paused = game.tick_paused,
    spoil_time_modifier = safe(function() return game.difficulty_settings.spoil_time_modifier end),
    technology_price_multiplier = safe(function() return game.difficulty_settings.technology_price_multiplier end),
    evolution_factor = safe(function() return game.forces.player.get_evolution_factor("nauvis") end),
  }
end

---@param stats LuaFlowStatistics
---@param totals table<string, number>
---@param kind string
local function collect(stats, totals, kind)
  local names = kind == "fluid" and prototypes.fluid or prototypes.item
  for name in pairs(names) do
    local amount = safe(function() return stats.get_input_count(name) end) or 0
    if amount > 0 then totals[(kind == "fluid" and "fluid:" or "") .. name] = amount end
  end
end

---@param surface LuaSurface
---@return table<string, table<string, number>>, table<string, table<string, number>>
local function capture_production(surface)
  local produced, consumed = {}, {}
  for _, kind in ipairs({"item", "fluid"}) do
    local stats = safe(function()
      return kind == "fluid" and game.forces.player.get_fluid_production_statistics(surface.name)
        or game.forces.player.get_item_production_statistics(surface.name)
    end)
    if stats then
      collect(stats, produced, kind)
      local names = kind == "fluid" and prototypes.fluid or prototypes.item
      for name in pairs(names) do
        local amount = safe(function() return stats.get_output_count(name) end) or 0
        if amount > 0 then consumed[(kind == "fluid" and "fluid:" or "") .. name] = amount end
      end
    end
  end
  return produced, consumed
end

-- build a record without storing it: snapshot_diff without
-- other_id compares against a live capture that must not change
-- the save (a read tool storing would evict hourly auto snapshots)
---@param s AutomatronState
---@param label string?
---@param kind string?
---@return SnapshotRecord
local function build(s, label, kind)
  kind = kind or "manual"
  local record = {label = validate_label(label or "snapshot"), kind = kind, tick = game.tick,
    config = capture_config(), entities = {}, researched = {}, produced = {}, consumed = {}}
  for _, surface in pairs(game.surfaces) do
    local by_name = {}
    for _, entity in ipairs(surface.find_entities_filtered({force = "player"})) do
      by_name[entity.name] = (by_name[entity.name] or 0) + 1
    end
    record.entities[surface.name] = by_name
    local produced, consumed = capture_production(surface)
    record.produced[surface.name] = produced
    record.consumed[surface.name] = consumed
  end
  for _, tech in pairs(game.forces.player.technologies) do
    if tech.researched then record.researched[#record.researched + 1] = tech.name end
  end
  table.sort(record.researched)
  s.snapshot_counter = (s.snapshot_counter or 0) + 1
  record.id = s.snapshot_counter
  return record
end

---@param s AutomatronState
---@param label string?
---@param kind string?
---@return SnapshotRecord
local function capture(s, label, kind)
  kind = kind or "manual"
  local record = build(s, label, kind)
  local bucket = store(s)[kind]
  bucket[#bucket + 1] = record
  local cap = kind == "auto" and AUTO_CAP or MANUAL_CAP
  while #bucket > cap do table.remove(bucket, 1) end
  return record
end

---@param s AutomatronState
---@param id integer
---@return SnapshotRecord
local function find(s, id)
  for _, kind in ipairs({"manual", "auto"}) do
    for _, record in ipairs(store(s)[kind]) do if record.id == id then return record end end
  end
  error("Unknown snapshot: " .. tostring(id))
end

---@param a SnapshotRecord
---@param b SnapshotRecord
---@return table<string, any>
local function diff(a, b)
  if b.tick < a.tick then error("snapshot b is older than snapshot a") end
  local minutes = (b.tick - a.tick) / TICKS_PER_MINUTE
  local added, removed = {}, {}
  local surfaces = {}
  for name in pairs(a.entities) do surfaces[name] = true end
  for name in pairs(b.entities) do surfaces[name] = true end
  for surface in pairs(surfaces) do
    local before, after = a.entities[surface] or {}, b.entities[surface] or {}
    local names = {}
    for name in pairs(before) do names[name] = true end
    for name in pairs(after) do names[name] = true end
    for name in pairs(names) do
      local delta = (after[name] or 0) - (before[name] or 0)
      if delta > 0 then
        added[surface] = added[surface] or {}
        added[surface][name] = delta
      elseif delta < 0 then
        removed[surface] = removed[surface] or {}
        removed[surface][name] = -delta
      end
    end
  end
  local done = {}
  for _, name in ipairs(a.researched) do done[name] = true end
  local research_completed = {}
  for _, name in ipairs(b.researched) do
    if not done[name] then research_completed[#research_completed + 1] = name end
  end
  table.sort(research_completed)
  local rows = {}
  for surface, totals in pairs(b.produced) do
    local before = a.produced[surface] or {}
    for name, total in pairs(totals) do
      local amount = total - (before[name] or 0)
      if amount > 0 then rows[#rows + 1] = {surface = surface, name = name, amount = amount,
        per_min = minutes > 0 and amount / minutes or 0} end
    end
  end
  table.sort(rows, function(x, y)
    if x.amount ~= y.amount then return x.amount > y.amount end
    if x.name ~= y.name then return x.name < y.name end
    return x.surface < y.surface
  end)
  while #rows > TOP_PRODUCED do table.remove(rows) end
  return {from_id = a.id, to_id = b.id, tick_delta = b.tick - a.tick,
    minutes_elapsed = minutes,
    entities_added = added, entities_removed = removed, research_completed = research_completed,
    top_produced = rows}
end

return {
  build = build,
  capture = capture,
  find = find,
  diff = diff,
  store = store,
  MANUAL_CAP = MANUAL_CAP,
  AUTO_CAP = AUTO_CAP,
}
