local planner = require("lib.planner")
local operations = {}

-- Sampled production flow: store one baseline per force/surface/item,
-- then return the delta since the last sample, per surface and quality.
local function window_ticks(window)
  if type(window) == "number" then return math.max(1, math.floor(window)) end
  local seconds = { ["5s"] = 5, ["1m"] = 60, ["5m"] = 300, ["1h"] = 3600, ["10h"] = 36000 }
  return math.floor((seconds[window] or 60) * 60)
end

---@class ProductionStatsResult
---@field item string
---@field surface string
---@field produced uint64|double
---@field consumed uint64|double
---@field tick integer

-- Flow statistics read: produced (input) and consumed (output) counts for
-- an item on the force, plus the current tick. The engine-side primitive
-- for rate-based production verification.
---@param s AutomatronState
---@param p OperationParams
---@return ProductionStatsResult
operations.production_stats = function(s, p)
  assert(p.item, "item is required")
  local force = game.forces[p.force or (s.agent and s.agent.valid and s.agent.force.name) or "player"]
  -- 2.x statistics are per-surface; measure on the agent's surface by default.
  local surface_name = p.surface or (s.agent and s.agent.valid and s.agent.surface.name) or "nauvis"
  local stats = force.get_item_production_statistics(surface_name)
  ---@diagnostic disable: assign-type-mismatch
  local produced = stats.get_input_count(p.item)
  local consumed = stats.get_output_count(p.item)
  local result = {
    item = p.item,
    surface = surface_name,
    produced = produced,
    consumed = consumed,
    tick = game.tick,
  }
  ---@diagnostic enable: assign-type-mismatch
  if p.window then
    -- Cumulative counts only: the delta is against the stored baseline,
    -- rewritten on every call, so the second call in a window is the flow.
    local key = force.name .. "/" .. surface_name .. "/" .. p.item
    s.production_samples = s.production_samples or {}
    local baseline = s.production_samples[key]
    result.window = p.window
    result.window_ticks = window_ticks(p.window)
    result.baseline_tick = baseline and baseline.tick or nil
    result.delta_produced = baseline and math.max(0, produced - baseline.produced) or produced
    result.delta_consumed = baseline and math.max(0, consumed - baseline.consumed) or consumed
    result.deficit = result.delta_consumed > result.delta_produced
    s.production_samples[key] = {produced = produced, consumed = consumed, tick = game.tick}
  end
  return result
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.production_sample = function(s, p)
  assert(p.item, "item is required")
  local force = game.forces[p.force or (s.agent and s.agent.valid and s.agent.force.name) or "player"]
  local surface_name = p.surface or (s.agent and s.agent.valid and s.agent.surface.name) or "nauvis"
  local stats = force.get_item_production_statistics(surface_name)
  ---@diagnostic disable: assign-type-mismatch
  local produced = stats.get_input_count(p.item)
  local consumed = stats.get_output_count(p.item)
  local key = force.name .. "/" .. surface_name .. "/" .. p.item
  s.production_samples = s.production_samples or {}
  local baseline = s.production_samples[key]
  local delta_produced, delta_consumed = produced, consumed
  if baseline then
    delta_produced = math.max(0, produced - baseline.produced)
    delta_consumed = math.max(0, consumed - baseline.consumed)
  end
  s.production_samples[key] = {produced = produced, consumed = consumed, tick = game.tick}
  return {item = p.item, surface = surface_name, produced = delta_produced,
    consumed = delta_consumed, window_ticks = window_ticks(p.window),
    baseline_tick = baseline and baseline.tick or nil, tick = game.tick}
end

---@param _s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.belt_route = function(_s, p)
  local from = assert(p.from_position, "from_position is required")
  local to = assert(p.to_position, "to_position is required")
  local fx, fy = from.x or 0, from.y or 0
  local tx, ty = to.x or 0, to.y or 0
  local dx, dy = tx - fx, ty - fy
  local length = math.max(math.abs(dx), math.abs(dy))
  local segments = {}
  local step = length > 0 and 1 / length or 0
  for i = 1, length do
    segments[#segments + 1] = {position = {x = fx + dx * step * i, y = fy + dy * step * i}}
  end
  local gaps = {}
  if length > 5 then
    gaps[#gaps + 1] = {position = {x = (fx + tx) / 2, y = (fy + ty) / 2},
      size = length, type = "underground-belt"}
  end
  table.sort(gaps, function(a, b) return a.size > b.size end)
  return {from_position = from, to_position = to, length = length,
    segments = segments, gaps = gaps}
end

---@param s AutomatronState
---@param p OperationParams
---@return PlanProductionResult
operations.plan_production = function(s, p)
  assert(p.item, "item is required")
  local force = game.forces[p.force or (s.agent and s.agent.valid and s.agent.force.name) or "player"]
  local rate = tonumber(p.rate) or 10
  return planner.plan(force, p.item, rate)
end

return {
  operations = operations,
}
