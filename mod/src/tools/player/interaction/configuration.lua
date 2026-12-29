local agent = require("lib.agent")
local scopes = require("lib.scopes")
local operations = {}

---@class ConfigureEntityResult
---@field name string
---@field position MapPosition
---@field direction integer

---@param s AutomatronState
---@param p OperationParams
---@return ConfigureEntityResult
operations.configure_entity = function(s, p)
  if not scopes.enabled("player") then error("player scope is disabled") end
  local e, a = agent.target(s, p)
  assert(e.force == a.force, "Cannot configure another force's entity")
  if p.recipe then e.set_recipe(p.recipe, p.quality) end
  if p.rotate then e.rotate{reverse = p.reverse or false} end
  if p.direction then e.direction = p.direction end
  if p.station_name then assert(e.type == "train-stop", "Target is not a station") e.backer_name = p.station_name end
  if p.control_parameters then
    local control = assert(e.get_or_create_control_behavior(), "Entity has no control behavior")
    control.parameters = p.control_parameters
  end
  return {name = e.name, position = e.position, direction = e.direction}
end

---@class EntityInventoryResult
---@field contents (ItemWithQualityCount)[]
---@field slots integer
---@field empty_slots integer
---@field bar integer
---@field free_slots integer

---@param s AutomatronState
---@param p OperationParams
---@return EntityInventoryResult
operations.entity_inventory = function(s, p)
  if not scopes.enabled("player") then error("player scope is disabled") end
  local e = agent.target(s, p)
  local inv = agent.inventory(e, p.inventory)
  -- count_empty_stacks ignores bar limits and misleads capacity checks;
  -- count only the empty stacks before the bar (KillM 0.1.14 by claudio_sbc).
  local bar = inv.supports_bar() and inv.get_bar() or (#inv + 1)
  local last = math.min(bar - 1, #inv)
  local free = 0
  for i = 1, last do
    if not inv[i].valid_for_read then free = free + 1 end
  end
  return {contents = inv.get_contents(), slots = #inv, empty_slots = inv.count_empty_stacks(),
    bar = bar, free_slots = free}
end

return {
  operations = operations,
}
