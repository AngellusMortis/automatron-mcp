-- Attention-focused perception: instead of full entity dumps that explode an
-- LLM's context, this module answers "what needs action right now?" with a
-- compact, token-efficient snapshot:
--
--   summary.by_type / by_status   counts for the whole scanned base
--   attention[]                   only the entities that need action, nearest first
--   power                         grid health in five numbers
--   research / phase              progression state and a 0-6 game phase
--   ghosts / deconstruction       counts of human-directed work
--
-- The scan is read-only and bounded by a configurable entity cap.
-- initiative reads: queueable research, lab count and
-- buildable ghosts, only when `initiative` is set.

local operations = {}

---@class AttentionResult
---@field surface string
---@field force string
---@field scanned integer
---@field capped boolean
---@field machines_total integer
---@field summary AttentionSummary
---@field attention AttentionEntry[]
---@field attention_total integer
---@field power AttentionPower
---@field research AttentionResearch
---@field phase integer
---@field ghosts integer
---@field deconstruction integer
---@field tick integer
---@field buildable_ghosts AttentionBuildableGhost[]?

---@class AttentionSummary
---@field by_type table<string, integer>
---@field by_status table<string, integer>

---@class AttentionEntry
---@field name string
---@field type string
---@field unit_number uint64?
---@field position MapPosition
---@field status string
---@field need string
---@field marked boolean?

---@class AttentionPower
---@field has_grid boolean
---@field generators table<string, integer>
---@field machines_no_power integer
---@field machines_low_power integer

---@class AttentionResearch
---@field current string?
---@field progress number
---@field queued integer
---@field queueable AttentionQueueable[]?
---@field labs integer?

---@class AttentionQueueable
---@field name string
---@field cost integer

---@class AttentionBuildableGhost
---@field name string
---@field position MapPosition
---@field surface string

local STATUS_NAMES = {}
for name, value in pairs(defines.entity_status) do
  STATUS_NAMES[value] = name
end

-- Statuses that mean "this machine needs attention", mapped to the action hint.
local ATTENTION_STATUS = {
  [defines.entity_status.no_power] = "power",
  [defines.entity_status.not_plugged_in_electric_network] = "power",
  [defines.entity_status.low_power] = "power",
  [defines.entity_status.no_fuel] = "fuel",
  [defines.entity_status.no_ingredients] = "ingredients",
  [defines.entity_status.item_ingredient_shortage] = "ingredients",
  [defines.entity_status.fluid_ingredient_shortage] = "fluid_ingredients",
  [defines.entity_status.no_input_fluid] = "fluid_ingredients",
  [defines.entity_status.missing_required_fluid] = "fluid_ingredients",
  [defines.entity_status.waiting_for_source_items] = "ingredients",
  [defines.entity_status.no_recipe] = "recipe",
  [defines.entity_status.recipe_not_researched] = "recipe",
  [defines.entity_status.full_output] = "output_full",
  [defines.entity_status.not_enough_space_in_output] = "output_full",
  [defines.entity_status.waiting_for_space_in_destination] = "output_full",
  [defines.entity_status.full_burnt_result_output] = "output_full",
  [defines.entity_status.no_ammo] = "ammo",
  [defines.entity_status.no_research_in_progress] = "research",
  [defines.entity_status.missing_science_packs] = "science_packs",
  [defines.entity_status.no_minable_resources] = "depleted",
}

-- Types that count as machines worth tracking.
local MACHINE_TYPES = {
  ["assembling-machine"] = true,
  furnace = true,
  ["mining-drill"] = true,
  lab = true,
  boiler = true,
  ["burner-generator"] = true,
  reactor = true,
  ["ammo-turret"] = true,
  ["rocket-silo"] = true,
}

local GENERATOR_TYPES = {
  ["steam-engine"] = true,
  ["steam-turbine"] = true,
  ["solar-panel"] = true,
  accumulator = true,
  reactor = true,
  ["burner-generator"] = true,
}

-- Science milestone technologies mapped to progression phases.
local PHASE_TECHS = {
  {phase = 1, techs = {"automation"}},
  {phase = 2, techs = {"logistics", "logistic-science-pack"}},
  {phase = 3, techs = {"military-science-pack"}},
  {phase = 4, techs = {"chemical-science-pack"}},
  {phase = 5, techs = {"production-science-pack", "utility-science-pack"}},
  {phase = 6, techs = {"rocket-silo", "space-science-pack"}},
}

local function compute_phase(force)
  local phase = 0
  for _, milestone in ipairs(PHASE_TECHS) do
    for _, tech_name in ipairs(milestone.techs) do
      local tech = force.technologies[tech_name]
      if tech and tech.researched and milestone.phase > phase then
        phase = milestone.phase
      end
    end
  end
  -- Phase 0 exception: some scenarios unlock automation at start; the trigger
  -- for "bootstrap done" is really the first lab research, so also accept any
  -- research beyond the trigger techs as bootstrap completion.
  if phase == 0 then
    local tech = force.technologies["automation"]
    if tech and tech.researched then phase = 1 end
  end
  return phase
end

local function distance_sq(a, b)
  local dx, dy = a.x - b.x, a.y - b.y
  return dx * dx + dy * dy
end

---@param s AutomatronState
---@param p OperationParams
---@return AttentionResult
local function scan(s, p)
  local surface = game.surfaces[p.surface or (s.agent and s.agent.valid and s.agent.surface.name) or "nauvis"]
  local force = game.forces[p.force or (s.agent and s.agent.valid and s.agent.force.name) or "player"]
  local center = p.position or (s.agent and s.agent.valid and s.agent.position) or {x = 0, y = 0}
  local cap = math.min(tonumber(p.scan_cap) or 2500, 10000)
  local attention_limit = math.min(tonumber(p.limit) or 20, 100)

  -- scan only machines and generators: filtering by type keeps the
  -- cap for what the loop uses, instead of whatever the engine
  -- returns first (belts, walls, ...)
  local scan_types = {}
  for type_name in pairs(MACHINE_TYPES) do scan_types[#scan_types + 1] = type_name end
  for type_name in pairs(GENERATOR_TYPES) do
    if not MACHINE_TYPES[type_name] then scan_types[#scan_types + 1] = type_name end
  end
  table.sort(scan_types)
  local filter = {force = force.name, type = scan_types, limit = math.floor(cap + 1)}
  if p.radius then
    filter.position = center
    filter.radius = tonumber(p.radius)
  end
  local entities = surface.find_entities_filtered(filter)
  local count_filter = {force = force.name}
  if p.radius then
    count_filter.position = center
    count_filter.radius = tonumber(p.radius)
  end
  local ghosts = surface.count_entities_filtered{
    type = "entity-ghost", force = force.name,
    position = count_filter.position, radius = count_filter.radius}
  local deconstruction = surface.count_entities_filtered{
    to_be_deconstructed = true, force = force.name,
    position = count_filter.position, radius = count_filter.radius}
  local has_grid = surface.count_entities_filtered{
    type = "electric-pole", force = force.name, limit = 1,
    position = count_filter.position, radius = count_filter.radius} > 0

  local by_type = {}
  local by_status = {}
  local attention = {}
  local machines_no_power, machines_low_power = 0, 0
  local machines_total = 0
  local generators = {}
  local scanned = 0

  for _, e in ipairs(entities) do
    if scanned >= cap then break end
    scanned = scanned + 1
    if not e.valid then goto continue end

    local entity_type = e.type
    if GENERATOR_TYPES[entity_type] then
      generators[entity_type] = (generators[entity_type] or 0) + 1
    end

    if MACHINE_TYPES[entity_type] then
      machines_total = machines_total + 1
      by_type[e.name] = (by_type[e.name] or 0) + 1
      local status = e.status
      if status then
        local status_name = STATUS_NAMES[status] or ("status_" .. tostring(status))
        by_status[status_name] = (by_status[status_name] or 0) + 1
        if status == defines.entity_status.no_power
          or status == defines.entity_status.not_plugged_in_electric_network then
          machines_no_power = machines_no_power + 1
        elseif status == defines.entity_status.low_power then
          machines_low_power = machines_low_power + 1
        end
        local hint = ATTENTION_STATUS[status]
        if hint and #attention < 500 then
          ---@diagnostic disable: need-check-nil
          local entry_position = {x = math.floor(e.position.x * 10 + 0.5) / 10,
            y = math.floor(e.position.y * 10 + 0.5) / 10}
          ---@diagnostic enable: need-check-nil
          attention[#attention + 1] = {
            name = e.name,
            type = entity_type,
            unit_number = e.unit_number,
            position = entry_position,
            status = status_name,
            need = hint,
            marked = e.to_be_deconstructed() or nil,
            dist = distance_sq(e.position, center),
          }
        end
      end
    end
    ::continue::
  end

  table.sort(attention, function(a, b) return a.dist < b.dist end)
  local compact_attention = {}
  for i = 1, math.min(attention_limit, #attention) do
    local entry = attention[i]
    if entry then
      entry.dist = nil
      compact_attention[#compact_attention + 1] = entry
    end
  end

  -- research state
  local current = force.current_research
  local queued = 0
  if force.research_queue then
    for _ in pairs(force.research_queue) do queued = queued + 1 end
  end
  local research = {
    current = current and current.name or nil,
    progress = force.research_progress,
    queued = queued,
  }
  local buildable_ghosts
  if p.initiative then
    local queueable = {}
    for _, tech in pairs(force.technologies) do
      if tech.enabled and not tech.researched and not tech.prototype.research_trigger then
        local prereqs_ok = true
        for _, prerequisite in pairs(tech.prerequisites) do
          if not prerequisite.researched then prereqs_ok = false break end
        end
        if prereqs_ok then
          local cost = tech.research_unit_count
          for _, ingredient in ipairs(tech.research_unit_ingredients) do
            cost = cost * ingredient.amount
          end
          queueable[#queueable + 1] = {name = tech.name, cost = cost}
        end
      end
    end
    table.sort(queueable, function(a, b)
      if a.cost ~= b.cost then return a.cost < b.cost end
      return a.name < b.name
    end)
    research.queueable = queueable
    research.labs = surface.count_entities_filtered{force = force.name, type = "lab"}
    buildable_ghosts = {}
    if s.agent and s.agent.valid then
      local inventory = s.agent.get_main_inventory()
      local found = surface.find_entities_filtered{
        position = center, radius = 64, type = "entity-ghost", limit = 10}
      for _, ghost in ipairs(found) do
        if #buildable_ghosts < 10 then
          local ok = false
          if ghost.type == "entity-ghost" and inventory then
            local items = ghost.ghost_prototype.items_to_place_this
            if items then
              ok = true
              for _, item in ipairs(items) do
                if inventory.get_item_count(item.name) < item.count then
                  ok = false
                  break
                end
              end
            end
          end
          if ok then
            buildable_ghosts[#buildable_ghosts + 1] = {
              name = ghost.ghost_name, position = ghost.position, surface = surface.name}
          end
        end
      end
    end
  end

  return {
    surface = surface.name,
    force = force.name,
    scanned = scanned,
    capped = #entities > cap,
    machines_total = machines_total,
    summary = {by_type = by_type, by_status = by_status},
    attention = compact_attention,
    attention_total = #attention,
    power = {
      has_grid = has_grid,
      generators = generators,
      machines_no_power = machines_no_power,
      machines_low_power = machines_low_power,
    },
    research = research,
    phase = compute_phase(force),
    ghosts = ghosts,
    deconstruction = deconstruction,
    tick = game.tick,
    buildable_ghosts = buildable_ghosts,
  }
end

---@param s AutomatronState
---@param p OperationParams
---@return AttentionResult
operations.attention = function(s, p)
  return scan(s, p or {})
end

return {
  scan = scan,
  operations = operations,
}
