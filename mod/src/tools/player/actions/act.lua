local agent = require("lib.agent")
local scopes = require("lib.scopes")
local operations = {}

---@class MoveToResult
---@field action_id string
---@field status string

---@param s AutomatronState
---@param p OperationParams
---@return MoveToResult
operations.move_to = function(s, p)
  if not scopes.enabled("player") then error("player scope is disabled") end
  local a = agent.alive(s)
  assert(p.surface == nil or p.surface == a.surface.name, "Movement cannot teleport between surfaces")
  assert(not s.action, "Another action is running; inspect or cancel it first")
  local goal = agent.map_position({x = p.x, y = p.y}, "goal")
  local within = p.within
  if within == nil then within = 0.5 end
  assert(type(within) == "number" and within > 0 and within <= 1000000, "within must be positive and in map bounds")
  local timeout = p.timeout
  assert(timeout == nil or (type(timeout) == "number" and timeout > 0 and timeout <= agent.UINT32_MAX / 60),
    "timeout must be a positive bounded number of seconds")
  local path_request = a.surface.request_path{
    bounding_box = a.prototype.collision_box, collision_mask = agent.path_collision_mask(a),
    start = a.position, goal = goal, force = a.force, radius = within,
    entity_to_ignore = a, pathfind_flags = {prefer_straight_paths = true}
  }
  local action = agent.begin(s, "move", p)
  action.goal, action.within, action.path_request = goal, within, path_request
  return {action_id = action.id, status = action.status}
end

---@class CraftResult
---@field action_id string
---@field queued integer

---@param s AutomatronState
---@param p OperationParams
---@return CraftResult
operations.craft = function(s, p)
  if not scopes.enabled("player") then error("player scope is disabled") end
  local a = agent.alive(s)
  assert(not s.action, "Another action is running")
  ---@diagnostic disable-next-line: unnecessary-assert
  assert(a.force.recipes[p.recipe] and a.force.recipes[p.recipe].enabled, "Recipe is unavailable")
  local count = p.count or 1
  assert(count > 0 and count % 1 == 0, "count must be a positive integer")
  local queued = a.begin_crafting{recipe = p.recipe, count = count, quality = p.quality}
  assert(queued > 0, "Missing crafting ingredients")
  local action = agent.begin(s, "craft", p)
  action.recipe, action.count = p.recipe, queued
  return {action_id = action.id, queued = queued}
end

---@class ShootAtResult
---@field action_id string
---@field status string

---@param s AutomatronState
---@param p OperationParams
---@return ShootAtResult
operations.shoot_at = function(s, p)
  if not scopes.enabled("player") then error("player scope is disabled") end
  local action = agent.begin(s, "shoot", p)
  action.goal = assert(p.position, "position is required")
  action.deadline = game.tick + 60 * math.min(p.seconds or 2, 30)
  return {action_id = action.id, status = "running"}
end

return {
  operations = operations,
}
