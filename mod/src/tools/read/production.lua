local planner = require("lib.planner")
local operations = {}

---@class ProductionStatsResult
---@field item string
---@field surface string
---@field produced uint64|double
---@field consumed uint64|double
---@field tick integer

-- Flow statistics read: produced (input) and consumed (output) counts for
-- an item on the force, plus the current tick. The engine-side primitive
-- for rate-based production verification (KillM 0.1.12 by claudio_sbc).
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
  return result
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
