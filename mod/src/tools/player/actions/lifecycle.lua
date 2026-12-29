local agent = require("lib.agent")
local scopes = require("lib.scopes")
local operations = {}

---@class ActionStatusResult
---@field action_id string?
---@field type string?
---@field status string
---@field detail string?
---@field started_tick integer?
---@field finished_tick integer?
---@field progress MoveProgress?

---@param s AutomatronState
---@param p OperationParams
---@return ActionStatusResult
operations.action_status = function(s, p)
  for _, action in ipairs({s.action or false, s.last_action or false}) do
    if action and (not p.action_id or action.id == p.action_id) then
      return {action_id = action.id, type = action.type, status = action.status,
              detail = action.detail, started_tick = action.started_tick,
              finished_tick = action.finished_tick,
              progress = action.type == "move" and agent.move_progress(action) or nil}
    end
  end
  return {status = "unknown"}
end

---@class CancelActionResult
---@field status string

---@param s AutomatronState
---@return CancelActionResult
operations.cancel_action = function(s)
  if not scopes.enabled("player") then error("player scope is disabled") end
  local a = agent.alive(s)
  if s.action and s.action.type == "craft" then
    while a.crafting_queue and #a.crafting_queue > 0 do
      a.cancel_crafting{index = 1, count = a.crafting_queue[1].count}
    end
  end
  agent.stop(s, "cancelled", "Cancelled by caller")
  return {status = "cancelled"}
end

return {
  operations = operations,
}
