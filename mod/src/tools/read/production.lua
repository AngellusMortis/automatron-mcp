local planner = require("lib.planner")
local M = {operations = {}}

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

M.operations.plan_production = function(s, p)
  assert(p.item, "item is required")
  local force = game.forces[p.force or (s.agent and s.agent.valid and s.agent.force.name) or "player"]
  local rate = tonumber(p.rate) or 10
  return planner.plan(force, p.item, rate)
end

return M
