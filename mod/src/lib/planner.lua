-- Production planner: an AND/OR search over the game's own recipes, resource
-- entities and technology tree. Given "item at R per minute", it derives from
-- the installed prototypes (base game + any mods) which recipe to use, which
-- research is still missing (prerequisites first), which machines can run the
-- recipe and how many the rate takes, and what each ingredient itself needs.
--
-- Nothing here is hand-written per item: the graph comes from the live game,
-- so modded recipes, machines and technologies are planned the same way.
-- This module is read-only: it never changes the world, the force or research.

---@class PlanBlocker
---@field code string
---@field what string
---@field text string

---@class PlanMachines
---@field name string
---@field per_minute number
---@field count integer
---@field alternatives string[]

---@class PlanNode
---@field item string
---@field rate number
---@field blockers PlanBlocker[]
---@field warnings string[]
---@field source string?
---@field resource string?
---@field recipe string?
---@field category string?
---@field per_craft number?
---@field handcraftable boolean?
---@field machines PlanMachines?
---@field ingredients PlanNode[]
---@field research_tech string?

---@class RecipeProduct
---@field name string?
---@field type string?
---@field amount number?
---@field amount_min number?
---@field amount_max number?
---@field probability number?

---@class PlanProductionResult
---@field item string
---@field rate number
---@field tree PlanNode
---@field research string[]
---@field blockers PlanBlocker[]
---@field warnings string[]
---@field feasible boolean

local MAX_DEPTH = 8
local MAX_NODES = 200

-- Factorio 2.x exposes recipe categories as an array (categories[1] is the
-- primary one); machines expose theirs as a name->true dictionary.
local function primary_category(recipe)
  local cats = recipe.categories
  if type(cats) == "table" then return cats[1] end
  return nil
end

local function has_category(recipe, name)
  local cats = recipe.categories
  if type(cats) ~= "table" then return false end
  for _, c in ipairs(cats) do
    if c == name then return true end
  end
  return false
end

-- Recipes that do not represent real production loops.
local function usable(recipe)
  if recipe.hidden then return false end
  if has_category(recipe, "recycling") then return false end
  if recipe.name:find("^fill%-.+%-barrel$") or recipe.name:find("^empty%-.+%-barrel$") then
    return false
  end
  if recipe.name:find("parameter", 1, true) then return false end
  -- Sentinel craft times are not production: logistics-magic mods (drone depots,
  -- request mechanisms) register recipes with astronomically long craft times
  -- that script intercepts rather than completing. Real recipes take seconds
  -- or minutes; nothing legitimate takes hours per craft.
  if (recipe.energy or 0) > 10000 then return false end
  return true
end

---@param product RecipeProduct
---@return number
local function product_amount(product)
  local base = product.amount or (((product.amount_min or 0) + (product.amount_max or 0)) / 2)
  return base * (product.probability or 1)
end

-- Pseudo-recipes (depot requests, scripting conveniences) are filtered out
-- prototype-driven, with no per-mod blacklist: a recipe only counts as a real
-- production method when some actual machine prototype supports its category.
-- item name -> recipes that produce it without consuming it (no catalyst loops)
local function build_index(machines)
  local index = {}
  for _, recipe in pairs(prototypes.recipe) do
    if usable(recipe) and machines[primary_category(recipe)] then
      local consumed = {}
      for _, ingredient in ipairs(recipe.ingredients) do
        consumed[ingredient.name] = true
      end
      for _, product in ipairs(recipe.products) do
        if product.type == "item" and not consumed[product.name] then
          index[product.name] = index[product.name] or {}
          table.insert(index[product.name], recipe)
        end
      end
    end
  end
  return index
end

-- recipe name -> technologies whose effects unlock it
local function build_unlock_index()
  local unlocks = {}
  for _, tech in pairs(prototypes.technology) do
    local effects = tech.effects
    if effects then
      for _, effect in ipairs(effects) do
        if effect.type == "unlock-recipe" and effect.recipe then
          unlocks[effect.recipe] = unlocks[effect.recipe] or {}
          table.insert(unlocks[effect.recipe], tech.name)
        end
      end
    end
  end
  return unlocks
end

-- machine prototypes (assembling machines and furnaces) by crafting category:
-- category -> list of {name, crafting_speed}, fastest first
local cached_machine_index
local function build_machine_index()
  if cached_machine_index then return cached_machine_index end
  local by_category = {}
  for _, proto in pairs(prototypes.entity) do
    if (proto.type == "assembling-machine" or proto.type == "furnace" or proto.type == "rocket-silo")
        and proto.crafting_categories then
      -- 2.x exposes crafting speed as a method; older versions as a property.
      local speed = 0
      local ok_m, v_m = pcall(function()
        local raw = proto.get_crafting_speed and proto.get_crafting_speed() or nil
        return raw and math.floor(raw) or nil
      end)
      if ok_m and type(v_m) == "number" then speed = v_m end
      if speed <= 0 then
        ---@diagnostic disable-next-line: undefined-field
        local ok_p, v_p = pcall(function() return math.floor(proto.crafting_speed) end)
        if ok_p and type(v_p) == "number" then speed = v_p end
      end
      if speed > 0 then
        for category, allowed in pairs(proto.crafting_categories) do
          if allowed then
            by_category[category] = by_category[category] or {}
            table.insert(by_category[category], {name = proto.name, crafting_speed = speed})
          end
        end
      end
    end
  end
  for _, list in pairs(by_category) do
    table.sort(list, function(a, b) return a.crafting_speed < b.crafting_speed end)
  end
  cached_machine_index = by_category
  return by_category
end

-- Items mineable from resource entities: item -> resource entity name
local function build_resource_index()
  local resources = {}
  for _, proto in pairs(prototypes.entity) do
    if proto.type == "resource" then
      local mineable = proto.mineable_properties
      if mineable and mineable.products then
        for _, product in ipairs(mineable.products) do
          if product.type == "item" and not resources[product.name] then
            resources[product.name] = proto.name
          end
        end
      end
    end
  end
  return resources
end

-- Unresearched technologies up to and including `name`, prerequisites first.
-- Accumulates into ctx.techs (ordered set); records blockers for unknown techs.
local function collect_tech_path(ctx, tech_name, stack)
  local tech = ctx.force.technologies[tech_name]
  if not tech then
    ctx.blockers[#ctx.blockers + 1] = {code = "UNKNOWN_TECH", what = tech_name,
      text = "no technology " .. tech_name}
    return
  end
  if tech.researched or ctx.tech_seen[tech_name] then return end
  if stack[tech_name] then
    ctx.blockers[#ctx.blockers + 1] = {code = "TECH_CYCLE", what = tech_name,
      text = tech_name .. " depends on itself"}
    return
  end
  stack[tech_name] = true
  for _, prereq in pairs(tech.prerequisites) do
    collect_tech_path(ctx, prereq.name, stack)
  end
  stack[tech_name] = nil
  if not ctx.tech_seen[tech_name] then
    ctx.tech_seen[tech_name] = true
    ctx.techs[#ctx.techs + 1] = tech_name
  end
end

-- Research needed to unlock `recipe_name`: the cheapest tech path among the
-- technologies that unlock it (fewest blockers, then fewest techs).
local function unlock_research(ctx, recipe_name)
  local tech_names = ctx.unlocks[recipe_name]
  if not tech_names then
    return nil  -- recipe is not unlockable by research (enabled from start or never available)
  end
  local best
  for _, tech_name in ipairs(tech_names) do
    if ctx.force.technologies[tech_name] and ctx.force.technologies[tech_name].researched then
      return {tech = tech_name}  -- already unlocked
    end
    local probe = {techs = {}, tech_seen = {}, blockers = {}, force = ctx.force}
    collect_tech_path(probe, tech_name, {})
    if not best or #probe.blockers < #best.blockers or
       (#probe.blockers == #best.blockers and #probe.techs < #best.techs) then
      best = {tech = tech_name, techs = probe.techs, blockers = probe.blockers}
    end
  end
  return best
end

-- The recipe to plan with for `item`: one the force already has enabled wins,
-- then the recipe named after the item, then main-product matches, then the
-- fewest ingredients.
local function choose_recipe(ctx, item)
  local candidates = ctx.index[item]
  if not candidates then return nil end
  local best, best_score
  for _, recipe in ipairs(candidates) do
    local force_recipe = ctx.force.recipes[recipe.name]
    local score = (force_recipe and force_recipe.enabled and 4 or 0)
      + (recipe.name == item and 2 or 0)
      + (recipe.main_product and recipe.main_product.name == item and 1 or 0)
      - #recipe.ingredients * 0.01
    if not best_score or score > best_score then
      best, best_score = recipe, score
    end
  end
  return best
end

-- Machines able to run a recipe category. Machines the force can actually
-- build (their item recipe is enabled) sort first — the slowest of those is
-- the cheapest adequate option; locked or exotic machines are kept only as
-- fallback information.
local function machines_for(ctx, category)
  local list = ctx.machines[category] or {}
  if ctx.machine_rank == nil then
    ctx.machine_rank = {}
    local probe = {}
    for _, machines in pairs(ctx.machines) do
      for _, m in ipairs(machines) do probe[m.name] = true end
    end
    for name in pairs(probe) do
      local recipe = ctx.force.recipes[name]
      ctx.machine_rank[name] = (recipe and recipe.enabled) and 0 or 1
    end
  end
  local sorted = {}
  for _, m in ipairs(list) do sorted[#sorted + 1] = m end
  table.sort(sorted, function(a, b)
    local ra, rb = ctx.machine_rank[a.name] or 1, ctx.machine_rank[b.name] or 1
    if ra ~= rb then return ra < rb end
    return a.crafting_speed < b.crafting_speed
  end)
  return sorted
end

local function rate_per_machine(recipe, machine_speed)
  -- products of the target item per minute on a machine with this speed
  local crafts_per_second = machine_speed / (recipe.energy or 0.5)
  return crafts_per_second * 60
end

local function plan_node(ctx, item, rate, depth, stack)
  ctx.nodes = ctx.nodes + 1
  local node = {item = item, rate = rate, blockers = {}, warnings = {}}
  if ctx.nodes > MAX_NODES then
    node.blockers[#node.blockers + 1] = {code = "PLAN_TOO_LARGE", what = item,
      text = "plan exceeds node cap"}
    return node
  end
  if depth > MAX_DEPTH then
    node.source = "unexpanded"
    node.warnings[#node.warnings + 1] = "depth cap reached; expand manually"
    return node
  end

  -- Mineable resource: the leaf of every chain.
  local resource = ctx.resources[item]
  if resource then
    node.source = "resource"
    node.resource = resource
    return node
  end

  if stack[item] then
    node.source = "cyclic"
    node.warnings[#node.warnings + 1] = "production cycle; must be supplied externally"
    return node
  end

  local recipe = choose_recipe(ctx, item)
  if not recipe then
    node.source = "none"
    node.blockers[#node.blockers + 1] = {code = "NO_RECIPE", what = item,
      text = "no recipe and no resource produces " .. item}
    return node
  end

  node.recipe = recipe.name
  node.category = primary_category(recipe)

  -- amount of `item` produced per craft of this recipe
  ---@type number
  local per_craft = 0
  for _, product in ipairs(recipe.products) do
    if product.type == "item" and product.name == item then
      per_craft = per_craft + product_amount(product)
    end
  end
  if per_craft <= 0 then per_craft = 1 end
  node.per_craft = per_craft

  -- hand-craftable?
  if primary_category(recipe) == "crafting" then
    node.handcraftable = true
  end

  -- machine requirements
  local machine_list = machines_for(ctx, primary_category(recipe))
  local enabled = ctx.force.recipes[recipe.name] and ctx.force.recipes[recipe.name].enabled
  if #machine_list > 0 then
    -- choose the slowest (cheapest) machine for the count estimate
    local machine = assert(machine_list[1])
    local per_minute = rate_per_machine(recipe, machine.crafting_speed) * per_craft
    node.machines = {
      name = machine.name,
      per_minute = math.floor(per_minute * 100 + 0.5) / 100,
      count = math.max(1, math.ceil(rate / math.max(per_minute, 0.001))),
      alternatives = (function()
        local alt = {}
        for i = 2, math.min(3, #machine_list) do
          local alternative = machine_list[i]
          if alternative then alt[#alt + 1] = alternative.name end
        end
        return alt
      end)(),
    }
  elseif not node.handcraftable then
    node.blockers[#node.blockers + 1] = {code = "NO_MACHINE", what = primary_category(recipe),
      text = "no machine supports category " .. tostring(primary_category(recipe))}
  end

  -- research needed for this recipe
  if not enabled then
    local unlock = unlock_research(ctx, recipe.name)
    if unlock and unlock.tech then
      node.research_tech = unlock.tech
      if not (ctx.force.technologies[unlock.tech] and ctx.force.technologies[unlock.tech].researched) then
        for _, tech_name in ipairs(unlock.techs or {}) do
          if not ctx.tech_seen[tech_name] then
            local probe = {techs = ctx.techs, tech_seen = ctx.tech_seen, blockers = ctx.blockers, force = ctx.force}
            collect_tech_path(probe, tech_name, {})
          end
        end
        for _, b in ipairs(unlock.blockers or {}) do
          node.blockers[#node.blockers + 1] = b
        end
      end
    elseif not unlock then
      node.blockers[#node.blockers + 1] = {code = "RECIPE_LOCKED", what = recipe.name,
        text = "no research unlocks " .. recipe.name}
    end
  end

  -- ingredients recurse
  stack[item] = true
  node.ingredients = {}
  for _, ingredient in ipairs(recipe.ingredients) do
    local per_minute = ingredient.amount * (rate / per_craft)
    if ingredient.type == "fluid" then
      node.warnings[#node.warnings + 1] = "requires fluid input: " .. ingredient.name
      node.ingredients[#node.ingredients + 1] = {
        item = ingredient.name, type = "fluid", rate = math.floor(per_minute * 100 + 0.5) / 100,
        source = "fluid", warnings = {}, blockers = {},
      }
    else
      node.ingredients[#node.ingredients + 1] = plan_node(ctx, ingredient.name, per_minute, depth + 1, stack)
    end
  end
  stack[item] = nil
  return node
end

-- Summarize: collect all blockers and warnings in the tree, flatten research.
local function summarize(root)
  local blockers, warnings = {}, {}
  local seen_b, seen_w = {}, {}
  local function walk(node)
    for _, b in ipairs(node.blockers or {}) do
      local k = b.code .. ":" .. tostring(b.what)
      if not seen_b[k] then seen_b[k] = true; blockers[#blockers + 1] = b end
    end
    for _, w in ipairs(node.warnings or {}) do
      if not seen_w[w] then seen_w[w] = true; warnings[#warnings + 1] = w end
    end
    for _, child in ipairs(node.ingredients or {}) do walk(child) end
  end
  walk(root)
  return blockers, warnings
end

-- Prototype-derived indexes read only `prototypes`, which cannot
-- change while a Lua state lives, so build each once.
local cached_index, cached_unlocks, cached_resources
---@param force LuaForce
---@param item string
---@param rate number
---@return PlanProductionResult
local function plan(force, item, rate)
  local machines = build_machine_index()
  local ctx = {
    force = force,
    index = cached_index or build_index(machines),
    unlocks = cached_unlocks or build_unlock_index(),
    machines = machines,
    resources = cached_resources or build_resource_index(),
    techs = {},
    tech_seen = {},
    blockers = {},
    nodes = 0,
  }
  if not cached_index then cached_index = ctx.index end
  if not cached_unlocks then cached_unlocks = ctx.unlocks end
  if not cached_resources then cached_resources = ctx.resources end
  local root = plan_node(ctx, item, rate, 0, {})
  local tree_blockers, warnings = summarize(root)
  for _, b in ipairs(ctx.blockers) do
    local k = b.code .. ":" .. tostring(b.what)
    local dup = false
    for _, eb in ipairs(tree_blockers) do
      if eb.code .. ":" .. tostring(eb.what) == k then dup = true break end
    end
    if not dup then tree_blockers[#tree_blockers + 1] = b end
  end
  return {
    item = item,
    rate = rate,
    tree = root,
    research = ctx.techs,
    blockers = tree_blockers,
    warnings = warnings,
    feasible = #tree_blockers == 0,
  }
end

return {
  plan = plan,
  build_machine_index = build_machine_index,
}
