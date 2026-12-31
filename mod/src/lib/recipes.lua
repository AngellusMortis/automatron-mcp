-- Recipe lookups: find recipes by name/product/ingredient, list the
-- machines that can run one, and expand one recipe's rates. Read-only:
-- nothing here changes the world, the force or research.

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
  local results = {}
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
      if keep then
        local entry = entry_of(proto)
        entry.enabled = fr ~= nil and fr.enabled or false
        results[#results + 1] = entry
      end
    end
  end
  table.sort(results, function(a, b) return a.name < b.name end)
  local out, offset, limit = {}, p.offset or 0, math.min(p.limit or 50, 500)
  for i = offset + 1, math.min(offset + limit, #results) do out[#out + 1] = results[i] end
  return {recipes = out, total = #results,
    next_offset = offset + limit < #results and offset + limit or nil}
end

---@param proto LuaEntityPrototype
---@return number
local function crafting_speed_of(proto)
  local ok, raw = pcall(function()
    return proto.get_crafting_speed and proto.get_crafting_speed() or nil
  end)
  if ok and type(raw) == "number" and raw > 0 then return math.floor(raw) end
  ---@diagnostic disable-next-line: undefined-field
  local ok2, v = pcall(function() return math.floor(proto.crafting_speed) end)
  if ok2 and type(v) == "number" then return v end
  return 0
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
  for _, entity in pairs(prototypes.entity) do
    if (entity.type == "assembling-machine" or entity.type == "furnace"
        or entity.type == "rocket-silo") and entity.crafting_categories then
      local speed = crafting_speed_of(entity)
      if speed > 0 then
        for category, allowed in pairs(entity.crafting_categories) do
          if allowed and categories[category] then
            local fr = force.recipes[entity.name]
            machines[#machines + 1] = {
              name = entity.name, crafting_speed = speed,
              ---@diagnostic disable-next-line: undefined-field
              module_slots = safe(function() return entity.module_slots end) or 0,
              researched = fr ~= nil and fr.enabled or false,
              category = category,
            }
            break
          end
        end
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
