local bp = require("lib.blueprints")
local world = require("lib.world")
local write_blueprints = require("tools.write.blueprints")
local scopes = require("lib.scopes")
local operations = {}

local function disabled()
  if not scopes.enabled("write") then error("write scope is disabled") end
end

---@class PlanResult
---@field id string
---@field label string
---@field status string
---@field surface string
---@field force string
---@field components PlanComponent[]
---@field applied_tick integer?
---@field created_ghosts integer?

---@class PlanComponent
---@field ref string
---@field source_ref string
---@field position MapPosition
---@field direction integer
---@field bounds SimpleBoundingBox
---@field entity_count integer?
---@field label string?

---@param s AutomatronState
---@param p OperationParams
---@return PlanResult
operations.plan_create = function(s, p)
  disabled()
  assert(type(p.components) == "table" and #p.components > 0, "Plan components are required")
  s.plans = s.plans or {}
  s.next_plan = (s.next_plan or 0) + 1
  local plan = {id = tostring(s.next_plan), label = p.label or "Construction plan", status = "draft",
                surface = world.surface(s, p).name, force = p.force or "player", components = {}}
  for _, component in ipairs(p.components) do
    local source = bp.resolve(s, component.ref)
    assert(not bp.children(source), "A plan component must reference a blueprint, not a book")
    local copy = write_blueprints.operations.blueprint_import(s, {data = bp.export(source)})
    local position = component.position
    plan.components[#plan.components + 1] = {ref = copy.ref, source_ref = component.ref,
      position = position, direction = component.direction or 0,
      bounds = bp.bounds(bp.resolve(s, copy.ref), position, component.direction),
      entity_count = copy.entity_count, label = component.label or copy.label}
  end
  s.plans[plan.id] = plan
  return plan
end

---@param s AutomatronState
---@param p OperationParams
---@return PlanResult
local function lookup(s, p)
    if not (s.plans and s.plans[p.plan_id]) then error("Unknown plan") end
  return s.plans[p.plan_id]
end

---@class PlanApplyResult
---@field plan_id string
---@field status string
---@field created_ghosts integer
---@field note string?

---@param s AutomatronState
---@param p OperationParams
---@return PlanApplyResult
operations.plan_apply = function(s, p)
  disabled()
  local plan = lookup(s, p)
  assert(p.mode == "ghosts", "Explicit mode=ghosts is required; real construction consumes normal supplies")
  if plan.status == "applied" then return {plan_id = plan.id, status = "already_applied", created_ghosts = 0} end
  local surface, created = game.surfaces[plan.surface], {}
  local ok, reason = pcall(function()
    for _, component in ipairs(plan.components) do
      local ghosts = bp.resolve(s, component.ref).build_blueprint{
        surface = surface, force = plan.force, position = component.position,
        direction = component.direction, build_mode = defines.build_mode.normal,
        skip_fog_of_war = true, raise_built = true}
      assert(ghosts and #ghosts > 0, "A component created no ghosts; placement may be blocked or already built")
      for _, ghost in pairs(ghosts) do if ghost.valid then created[#created + 1] = ghost end end
    end
  end)
  if not ok then
    for _, ghost in pairs(created) do
      if ghost.valid and (ghost.type == "entity-ghost" or ghost.type == "tile-ghost") then
        ghost.destroy{raise_destroy = true}
      end
    end
    error(tostring(reason))
  end
  ---@diagnostic disable-next-line: assign-type-mismatch
  plan.status, plan.applied_tick, plan.created_ghosts = "applied", game.tick, #created
  return {plan_id = plan.id, status = "applied", created_ghosts = #created,
          note = "Native construction robots may build these ghosts immediately if supplied."}
end

return {
  operations = operations,
}
