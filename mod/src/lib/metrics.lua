-- adapted from Factorio MCP Server 1.0.3 (chengjiang, GPLv3) — idea only, no code copied

local function safe(fn)
  local ok, value = pcall(fn)
  return ok and value or nil
end

local function mod_list()
  local mods = {}
  for name, version in pairs(script.active_mods) do
    mods[#mods + 1] = {name = name, version = version}
  end
  table.sort(mods, function(a, b) return a.name < b.name end)
  return mods
end

---@class ServerStatusResult
---@field tick integer
---@field tick_paused boolean
---@field speed number
---@field connected_players integer
---@field total_players integer
---@field factorio_version string
---@field active_mods ActiveModEntry[]
---@field save_name string?
---@field difficulty integer?
---@field spoil_time_modifier number?
---@field technology_price_multiplier number?
---@field evolution number?

---@class ActiveModEntry
---@field name string
---@field version string

---@return ServerStatusResult
local function get_server_status()
  local difficulty = safe(function() return game.difficulty end)
  return {
    tick = game.tick,
    tick_paused = game.tick_paused,
    speed = game.speed,
    connected_players = #game.connected_players,
    total_players = #game.players,
    factorio_version = script.active_mods.base,
    active_mods = mod_list(),
    save_name = nil, -- the 2.1 API exposes no save name
    difficulty = difficulty,
    spoil_time_modifier = safe(function() return game.difficulty_settings.spoil_time_modifier end),
    technology_price_multiplier = safe(function() return game.difficulty_settings.technology_price_multiplier end),
    evolution = safe(function() return game.forces.player.get_evolution_factor("nauvis") end),
  }
end

---@class PerformanceMetricsResult
---@field ups number?
---@field game_speed number
---@field tick_paused boolean
---@field tick integer

---@param s AutomatronState
---@return PerformanceMetricsResult
local function get_performance_metrics(s)
  -- Rolling window of recent tick observations in storage. The runtime
  -- sandbox has no wall clock, so once the window advances UPS is the
  -- nominal ticks per wall-clock second at the current game speed.
  s.perf_window = s.perf_window or {}
  local window = s.perf_window
  window[#window + 1] = {tick = game.tick}
  if #window > 10 then table.remove(window, 1) end
  local ups = nil
  if #window >= 2 then
    local first, last = window[1], window[#window]
    if first and last and last.tick > first.tick then ups = 60 * game.speed end
  end
  return {ups = ups, game_speed = game.speed, tick_paused = game.tick_paused, tick = game.tick}
end

---@class MemoryMetricsResult
---@field connected_players integer
---@field surfaces SurfaceChunkEntry[]
---@field forces ForceResearchEntry[]

---@class SurfaceChunkEntry
---@field name string
---@field loaded_chunks integer?

---@class ForceResearchEntry
---@field name string
---@field research_queue_length integer

---@return MemoryMetricsResult
local function get_memory_metrics()
  local surfaces, forces = {}, {}
  for _, surface in pairs(game.surfaces) do
    surfaces[#surfaces + 1] = {
      name = surface.name,
      ---@diagnostic disable-next-line: undefined-field
      loaded_chunks = safe(function() return #surface.chunks end),
    }
  end
  table.sort(surfaces, function(a, b) return a.name < b.name end)
  for _, force in pairs(game.forces) do
    forces[#forces + 1] = {name = force.name,
      research_queue_length = safe(function() return #force.research_queue end) or 0}
  end
  table.sort(forces, function(a, b) return a.name < b.name end)
  return {connected_players = #game.connected_players, surfaces = surfaces, forces = forces}
end

---@class EntityMetricsResult
---@field surfaces SurfaceCensus[]

---@class SurfaceCensus
---@field name string
---@field total integer
---@field top_types EntityTypeCount[]
---@field top_forces EntityForceCount[]

---@class EntityTypeCount
---@field name string
---@field count integer

---@class EntityForceCount
---@field name string
---@field count integer

local TOP_LIMIT = 5

---@param surface LuaSurface
---@return integer
local function census_total(surface)
  return safe(function() return surface.count_entities_filtered({}) end) or 0
end

---@return EntityMetricsResult
local function get_entity_metrics()
  local surfaces = {}
  for _, surface in pairs(game.surfaces) do
    local sample = safe(function() return surface.find_entities_filtered({limit = 500}) end) or {}
    local by_type, by_force = {}, {}
    for _, entity in ipairs(sample) do
      by_type[entity.name] = (by_type[entity.name] or 0) + 1
      by_force[entity.force.name] = (by_force[entity.force.name] or 0) + 1
    end
    local function ranked(counts)
      local entries = {}
      for name, seen in pairs(counts) do entries[#entries + 1] = {name = name, seen = seen} end
      table.sort(entries, function(a, b) return a.seen > b.seen end)
      local out = {}
      for i = 1, math.min(TOP_LIMIT, #entries) do
        local name = entries[i].name
        out[#out + 1] = {name = name,
          count = safe(function() return surface.count_entities_filtered({name = name}) end) or 0}
      end
      return out
    end
    surfaces[#surfaces + 1] = {name = surface.name, total = census_total(surface),
      top_types = ranked(by_type), top_forces = ranked(by_force)}
  end
  table.sort(surfaces, function(a, b) return a.name < b.name end)
  return {surfaces = surfaces}
end

return {
  get_server_status = get_server_status,
  get_performance_metrics = get_performance_metrics,
  get_memory_metrics = get_memory_metrics,
  get_entity_metrics = get_entity_metrics,
}
