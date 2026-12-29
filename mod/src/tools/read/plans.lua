local operations = {}

---@param s AutomatronState
---@param p OperationParams
---@return PlanResult
local function lookup(s, p)
    if not (s.plans and s.plans[p.plan_id]) then error("Unknown plan") end
  return s.plans[p.plan_id]
end

---@param s AutomatronState
---@param p OperationParams
---@return PlanResult
operations.plan_inspect = function(s, p)
  return lookup(s, p)
end

---@class PlanPreviewResult
---@field plan_id string
---@field status string
---@field created_ghosts integer
---@field note string

---@param s AutomatronState
---@param p OperationParams
---@return PlanPreviewResult
operations.plan_preview = function(s, p)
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

return {
  operations = operations,
}
