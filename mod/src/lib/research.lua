-- Research status: what is being researched, what is queued, what
-- can be researched now, and what one technology still needs.

---@param fn fun(): any
---@return any
local function safe(fn)
  local ok, value = pcall(fn)
  return ok and value or nil
end

---@param s AutomatronState
---@param p OperationParams
---@return LuaForce
local function force_of(s, p)
  return game.forces[p.force or (s.agent and s.agent.valid and s.agent.force.name) or "player"]
end

---@param tech LuaTechnology
---@return number
local function cost_of(tech)
  local cost = tech.research_unit_count or 0
  for _, ingredient in ipairs(tech.research_unit_ingredients or {}) do
    cost = cost * (ingredient.amount or 0)
  end
  return cost
end

-- A craft-item research trigger: progress is how many of the
-- trigger item have been crafted by anyone on the force.
---@param tech LuaTechnology
---@return table<string, any>?
local function trigger_entry(tech)
  local trigger = tech.prototype.research_trigger
  if not trigger or trigger.type ~= "craft-item" then return nil end
  -- item is an ItemIDFilter: a plain name, or a struct with .name
  local item = type(trigger.item) == "table" and trigger.item.name or trigger.item
  local need = trigger.count or 1
  local done = math.min(storage.craft_totals and storage.craft_totals[item] or 0, need)
  return {name = tech.name, item = item, need = need, done = done,
    researched = tech.researched}
end

---@param tech LuaTechnology
---@return table<string, any>
local function technology_entry(tech)
  local prerequisites, unmet = {}, {}
  for _, prerequisite in pairs(tech.prerequisites or {}) do
    prerequisites[#prerequisites + 1] = prerequisite.name
    if not prerequisite.researched then unmet[#unmet + 1] = prerequisite.name end
  end
  table.sort(prerequisites)
  table.sort(unmet)
  local unlocks = {}
  for _, effect in ipairs(tech.prototype.effects or {}) do
    if effect.type == "unlock-recipe" then unlocks[#unlocks + 1] = effect.recipe end
  end
  table.sort(unlocks)
  return {name = tech.name, researched = tech.researched, enabled = tech.enabled,
    cost = {count = tech.research_unit_count,
      ingredients = tech.research_unit_ingredients,
      energy = tech.research_unit_energy},
    prerequisites = prerequisites, unlocks = unlocks, unmet = unmet,
    trigger = trigger_entry(tech)}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function research_status(s, p)
  local force = force_of(s, p)
  local queue = {}
  for _, entry in ipairs(force.research_queue or {}) do
    queue[#queue + 1] = safe(function() return entry.name end)
  end
  local current = force.current_research
  local available = {}
  for _, tech in pairs(force.technologies) do
    if tech.enabled and not tech.researched and not tech.prototype.research_trigger then
      local ok = true
      for _, prerequisite in pairs(tech.prerequisites) do
        if not prerequisite.researched then ok = false break end
      end
      if ok then available[#available + 1] = {name = tech.name, cost = cost_of(tech)} end
    end
  end
  table.sort(available, function(a, b)
    if a.cost ~= b.cost then return a.cost > b.cost end
    return a.name < b.name
  end)
  local triggers = {}
  for _, tech in pairs(force.technologies) do
    if tech.enabled and not tech.researched then
      local entry = trigger_entry(tech)
      if entry then triggers[#triggers + 1] = entry end
    end
  end
  table.sort(triggers, function(a, b) return a.name < b.name end)
  local result = {
    current = current and current.name or nil,
    progress = safe(function() return force.research_progress end) or 0,
    queue = queue,
    available = available,
    triggers = triggers,
  }
  ---@diagnostic disable-next-line: undefined-field
  if p.technology then
    ---@diagnostic disable-next-line: undefined-field
    local tech = force.technologies[p.technology]
    ---@diagnostic disable-next-line: undefined-field
    if not tech then error("Unknown technology: " .. tostring(p.technology)) end
    result.technology = technology_entry(tech)
  end
  return result
end

return {
  research_status = research_status,
}
