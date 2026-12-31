-- Recipe lookups: find recipes by name/product/ingredient, list the
-- machines that can run one, and expand one recipe's rates. Read-only:
-- nothing here changes the world, the force or research.
local planner = require("lib.planner")

---@param fn fun(): any
---@return any
local function safe(fn)
  local ok, value = pcall(fn)
  return ok and value or nil
end

---@param recipe string
---@return LuaRecipePrototype
local function recipe_of(recipe)
  local proto = prototypes.recipe[recipe]
  if not proto then error("Unknown recipe: " .. tostring(recipe)) end
  return proto
end

local function force_of(s, p)
  return game.forces[p.force or (s.agent and s.agent.valid and s.agent.force.name) or "player"]
end

---@param proto LuaRecipePrototype
---@return table<string, any>
local function entry_of(proto)
  return {name = proto.name, enabled = false,
    categories = proto.categories, energy = proto.energy,
    ingredients = proto.ingredients, products = proto.products}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function find_recipes(s, p)
  local force = force_of(s, p)
  local matched = {}
  for name, proto in pairs(prototypes.recipe) do
    local fr = force.recipes[name]
    if not fr or (p.include_locked or fr.enabled) then
      local keep = true
      if p.query then
        keep = name:find(p.query, 1, true) ~= nil
        if not keep then
          for _, ingredient in ipairs(proto.ingredients) do
            if ingredient.name:find(p.query, 1, true) then keep = true break end
          end
        end
        if not keep then
          for _, product in ipairs(proto.products) do
            if product.name:find(p.query, 1, true) then keep = true break end
          end
        end
      end
      if keep and p.category then
        keep = false
        for _, c in ipairs(proto.categories or {}) do
          if c == p.category then keep = true break end
        end
      end
      if keep then matched[#matched + 1] = name end
    end
  end
  table.sort(matched)
  local out, offset, limit = {}, p.offset or 0, math.min(p.limit or 50, 500)
  for i = offset + 1, math.min(offset + limit, #matched) do
    ---@diagnostic disable-next-line: undefined-field
    local entry = entry_of(prototypes.recipe[matched[i]])
    local fr = force.recipes[matched[i]]
    entry.enabled = fr ~= nil and fr.enabled or false
    out[#out + 1] = entry
  end
  return {recipes = out, total = #matched,
    next_offset = offset + limit < #matched and offset + limit or nil}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function recipe_machines(s, p)
  local proto = recipe_of(assert(p.recipe, "recipe is required"))
  local force = force_of(s, p)
  local categories = {}
  for _, c in ipairs(proto.categories or {}) do categories[c] = true end
  local machines = {}
  -- Reuse the planner's prototype index; only the force check is per call.
  local index = planner.build_machine_index()
  local seen = {}
  for category in pairs(categories) do
    for _, entry in ipairs(index[category] or {}) do
      if not seen[entry.name] then
        seen[entry.name] = true
        local entity = prototypes.entity[entry.name]
        local fr = force.recipes[entry.name]
        machines[#machines + 1] = {
          name = entry.name, crafting_speed = entry.crafting_speed,
          ---@diagnostic disable-next-line: undefined-field
          module_slots = safe(function() return entity.module_slots end) or 0,
          researched = fr ~= nil and fr.enabled or false,
          category = category,
        }
      end
    end
  end
  table.sort(machines, function(a, b) return a.crafting_speed < b.crafting_speed end)
  return {recipe = p.recipe, category = (proto.categories or {})[1], machines = machines}
end

local function per_minute(amount, energy)
  if not energy or energy <= 0 then return 0 end
  return amount * 3600 / (energy * 60)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function recipe_details(s, p)
  local proto = recipe_of(assert(p.recipe, "recipe is required"))
  local force = force_of(s, p)
  local energy = proto.energy or 0
  local ingredients, products = {}, {}
  for _, ingredient in ipairs(proto.ingredients) do
    local amount = ingredient.amount or 0
    ingredients[#ingredients + 1] = {name = ingredient.name, type = ingredient.type,
      count = amount, per_minute = per_minute(amount, energy)}
  end
  for _, product in ipairs(proto.products) do
    local amount = product.amount or (((product.amount_min or 0) + (product.amount_max or 0)) / 2)
    products[#products + 1] = {name = product.name, type = product.type,
      count = amount, per_minute = per_minute(amount, energy)}
  end
  return {name = proto.name, enabled = force.recipes[proto.name] ~= nil
      and force.recipes[proto.name].enabled or false,
    categories = proto.categories, energy = energy,
    main_product = safe(function() return proto.main_product and proto.main_product.name end),
    hidden = proto.hidden or false,
    ---@diagnostic disable-next-line: undefined-field
    requester = safe(function() return proto.requester end) or false,
    ingredients = ingredients, products = products}
end

return {
  find_recipes = find_recipes,
  recipe_machines = recipe_machines,
  recipe_details = recipe_details,
}
