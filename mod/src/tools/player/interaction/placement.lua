local agent = require("lib.agent")
local world = require("lib.world")
local M = {operations = {}}

M.operations.preflight_action = function(s, p)
  local a = agent.alive(s)
  local stand
  if p.stand_position ~= nil then stand = agent.map_position(p.stand_position, "stand_position") end
  if p.kind == "pickup" then
    local count = p.count
    if count == nil then count = 1 end
    assert(agent.positive_integer(count, agent.UINT32_MAX), "Invalid count")
    local entity, target_reason = agent.transfer_target(s, a, p)
    if not entity or target_reason == "wrong_surface" then
      local same_surface = target_reason ~= "wrong_surface"
      return {can_now=false, reason=target_reason, tick=game.tick, surface=(entity or a).surface.name,
        checks={idle=not s.action, same_surface=same_surface, reach=false},
        transferable=0, partial=true, capacity_is_estimate=true,
        candidate=agent.stand_candidate(a, stand, same_surface, false, true)}
    end
    local reachable = target_reason == "ok"
    local source = agent.inventory(entity, p.inventory)
    local stack = {name=p.item, quality=p.quality or "normal", count=1}
    local stock = source.get_item_count(stack)
    local destination = a.get_main_inventory()
    local capacity = destination.get_insertable_count(stack)
    local insertable = capacity > 0 and destination.can_insert(stack)
    local transferable = insertable and math.min(count, stock, capacity) or 0
    local checks = {idle=not s.action, same_surface=true, reach=reachable,
                    stock=stock, capacity=capacity, insertable=insertable}
    local reason = not checks.idle and "action_running" or
      stock == 0 and "missing_item" or not insertable and "inventory_full" or
      target_reason
    -- Centre-to-centre omits the target's extent; do not use it in place of
    -- native can_reach_entity once the character is actually there.
    local estimate = stand ~= nil and agent.distance(stand, entity.position) <= a.reach_distance
    return {can_now=reason == "ok", reason=reason, tick=game.tick, surface=entity.surface.name,
      checks=checks, transferable=transferable, partial=transferable < count,
      capacity_is_estimate=true, candidate=agent.stand_candidate(a, stand, true, estimate, true)}
  end
  assert(p.kind == "place", "Unsupported preflight kind")
  local checks, reason, args = agent.check_placement(s, a, p)
  return {can_now = reason == "ok", reason = reason, tick = game.tick,
          surface = a.surface.name, checks = checks,
          candidate = agent.stand_candidate(a, stand, checks.same_surface,
            stand and agent.in_build_reach(a, stand, args.position), false)}
end

M.operations.place_entity = function(s, p)
  local a = agent.alive(s)
  local _, reason, args, stack = agent.check_placement(s, a, p)
  assert(reason == "ok", agent.placement_errors[reason])
  assert(a.remove_item(stack) == 1, "Could not reserve the construction item")
  args.raise_built = true
  local ok, entity = pcall(a.surface.create_entity, args)
  if not ok or not entity then
    a.insert(stack)
    error(ok and "Placement failed; item returned" or tostring(entity))
  end
  world.remember(s, entity)
  return {unit_number = entity.unit_number, name = entity.name, position = entity.position,
          quality = entity.quality.name}
end

return M
