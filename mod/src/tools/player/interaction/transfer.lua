local agent = require("lib.agent")
local scopes = require("lib.scopes")
local operations = {}

---@class TransferItemsResult
---@field transferred integer
---@field source_count integer
---@field destination_count integer

---@param s AutomatronState
---@param p OperationParams
---@return TransferItemsResult
operations.transfer_items = function(s, p)
  if not scopes.enabled("player") then error("player scope is disabled") end
  assert(not s.action, "Another action is running")
  local a = agent.alive(s)
  local e, reason = agent.transfer_target(s, a, p, true)
  assert(reason == "ok", agent.transfer_target_errors[reason])
  local entity_inv, agent_inv = agent.inventory(e, p.inventory), a.get_main_inventory()
  local source, destination = agent_inv, entity_inv
  if p.direction == "from_entity" then source, destination = entity_inv, agent_inv
  else assert(p.direction == "to_entity", "direction must be to_entity or from_entity") end
  assert(type(p.count) == "number" and p.count > 0 and p.count % 1 == 0, "Invalid count")
  local stack = {name = p.item, quality = p.quality or "normal", count = p.count}
  local removed = source.remove(stack)
  stack.count = removed
  local inserted = removed > 0 and destination.insert(stack) or 0
  if inserted < removed then
    stack.count = math.floor(removed - inserted)
    source.insert(stack)
  end
  return {transferred = inserted, source_count = source.get_item_count(stack),
          destination_count = destination.get_item_count(stack)}
end

return {
  operations = operations,
}
