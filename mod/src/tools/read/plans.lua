local M = {operations = {}}

local function lookup(s, p)
  ---@diagnostic disable-next-line: unnecessary-assert
  return assert(s.plans and s.plans[p.plan_id], "Unknown plan")
end

M.operations.plan_inspect = function(s, p)
  return lookup(s, p)
end

M.operations.plan_preview = function(s, p)
  local plan = lookup(s, p)
  local ttl = math.floor(60 * (p.seconds or 60))
  for _, component in ipairs(plan.components) do
    rendering.draw_rectangle{surface = plan.surface, left_top = component.bounds.left_top,
      right_bottom = component.bounds.right_bottom, color = {r = 0.2, g = 0.8, b = 1},
      width = 3, time_to_live = ttl, forces = {plan.force}}
    rendering.draw_text{surface = plan.surface, target = component.bounds.left_top,
      text = component.label or component.ref, color = {r = 0.2, g = 0.8, b = 1},
      scale = 1.5, time_to_live = ttl, forces = {plan.force}}
  end
  return {plan_id = plan.id, status = "preview", created_ghosts = 0,
          note = "Visual overlay only. No buildings, ghosts or deconstruction orders were created."}
end

return M
