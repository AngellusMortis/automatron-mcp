local agent = require("lib.agent")
local scopes = require("lib.scopes")
local operations = {}

---@class MineEntityResult
---@field action_id string
---@field status string

---@param s AutomatronState
---@param p OperationParams
---@return MineEntityResult
operations.mine_entity = function(s, p)
  if not scopes.enabled("player") then error("player scope is disabled") end
  local e, a = agent.target(s, p)
  assert(e.force == a.force or e.force.name == "neutral", "Cannot mine another force's entity")
  local action = agent.begin(s, "mine", p)
  action.target, action.count = e, p.count or 1
  action.start_count = a.get_main_inventory().get_item_count()
  return {action_id = action.id, status = "running"}
end

---@class DeconstructEntityResult
---@field action_id string
---@field status string
---@field marked_for_deconstruction boolean

---@param s AutomatronState
---@param p OperationParams
---@return DeconstructEntityResult
operations.deconstruct_entity = function(s, p)
  if not scopes.enabled("player") then error("player scope is disabled") end
  local e, a = agent.target(s, p)
  assert(e.force == a.force or e.force.name == "neutral", "Cannot deconstruct another force's entity")
  assert(e.type ~= "character" and e.type ~= "unit"
    and e.type ~= "item-entity" and e.type ~= "entity-ghost" and e.type ~= "tile-ghost",
    "Target cannot be deconstructed")
  -- mark when the engine allows it; wrecks like crash-site-spaceship are
  -- minable but not deconstructable, so the mine still runs unmarked.
  -- KillM 0.1.23 by claudio_sbc.
  local ok, marked = pcall(function()
    e.order_deconstruction(a.force)
    return e.to_be_deconstructed()
  end)
  local action = agent.begin(s, "mine", p)
  action.target, action.count = e, p.count or 1
  action.require_marked = ok and marked == true
  action.start_count = a.get_main_inventory().get_item_count()
  return {action_id = action.id, status = "running", marked_for_deconstruction = action.require_marked}
end

return {
  operations = operations,
}
