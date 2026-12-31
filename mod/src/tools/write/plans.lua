local bp = require("lib.blueprints")
local world = require("lib.world")
local write_blueprints = require("tools.write.blueprints")
local scopes = require("lib.scopes")
local operations = {}

local function disabled()
  if not scopes.enabled("write") then error("write scope is disabled") end
end

---@param origin SimpleBoundingBox
---@param position MapPosition
---@return SimpleBoundingBox
local function translated(origin, position)
  ---@diagnostic disable: need-check-nil, assign-type-mismatch
  return {left_top = {x = origin.left_top.x + position.x, y = origin.left_top.y + position.y},
    right_bottom = {x = origin.right_bottom.x + position.x, y = origin.right_bottom.y + position.y}}
  ---@diagnostic enable: need-check-nil, assign-type-mismatch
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
  -- Import one copy per distinct ref, and compute bounds once per
  -- ref and direction: bounds only translate with the position.
  local copies, origins = {}, {}
  for _, component in ipairs(p.components) do
    local copy = copies[component.ref]
    if not copy then
      local source = bp.resolve(s, component.ref)
      assert(not bp.children(source), "A plan component must reference a blueprint, not a book")
      copy = write_blueprints.operations.blueprint_import(s, {data = bp.export(source)})
      copies[component.ref] = copy
    end
    local direction = component.direction or 0
    local key = component.ref .. ":" .. direction
    if not origins[key] then
      origins[key] = bp.bounds(bp.resolve(s, copy.ref), {x = 0, y = 0}, direction)
    end
    local origin = assert(origins[key])
    local position = component.position
    plan.components[#plan.components + 1] = {ref = copy.ref, source_ref = component.ref,
      position = position, direction = direction, bounds = translated(origin, position),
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
