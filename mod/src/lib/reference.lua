-- Game reference: the loaded mod set's own prototype data, cached
-- per mod set in storage and rebuilt only when the mod-set hash
-- changes. Every optional field is pcall-guarded: a prototype
-- without `minable` must not error the whole call.

---@param fn fun(): any
---@return any
local function safe(fn)
  local ok, value = pcall(fn)
  return ok and value or nil
end

---@param s AutomatronState
---@return table<string, any>
local function store(s)
  if not s.reference then s.reference = {} end
  return s.reference
end

---@return string
local function mod_set_hash()
  local parts = {}
  local names = {}
  for name in pairs(script.active_mods) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do parts[#parts + 1] = name .. "=" .. tostring(script.active_mods[name]) end
  return table.concat(parts, "|")
end

---@param proto any
---@return table<string, any>?
local function entity_entry(proto)
  local props = safe(function() return proto.mineable_properties end)
  local minable = props and props.minable
  local results = {}
  if minable and props.products then
    for _, product in ipairs(props.products) do
      results[#results + 1] = {name = product.name, count = product.amount or 0}
    end
  end
  local energy = safe(function()
    local source = proto.electric_energy_source_prototype
        or proto.fluid_energy_source_prototype
        or proto.heat_energy_source_prototype
        or proto.void_energy_source_prototype
    return source
  end)
  return {name = proto.name,
    type = safe(function() return proto.type end),
    ---@diagnostic disable-next-line: need-check-nil
    collision_box = safe(function() return proto.collision_box end),
    mine_time = minable and props.mining_time or nil,
    minable = minable or false,
    minable_results = #results > 0 and results or nil,
    ---@diagnostic disable-next-line: undefined-field
    crafting_speed = safe(function() return proto.get_crafting_speed and proto.get_crafting_speed() end)
      or safe(function() return proto.crafting_speed end),
    ---@diagnostic disable-next-line: undefined-field
    module_slots = safe(function() return proto.module_slots end),
    ---@diagnostic disable-next-line: undefined-field
    pollution = safe(function() return proto.pollution end),
    energy_source = energy and {type = safe(function() return energy.type end),
      usage = safe(function() return energy.usage end)} or nil}
end

---@param proto any
---@return table<string, any>
local function item_entry(proto)
  return {name = proto.name, stack_size = safe(function() return proto.stack_size end),
    ---@diagnostic disable-next-line: undefined-field
    place_result = safe(function() return proto.place_result end)}
end

---@param proto any
---@return table<string, any>
local function recipe_entry(proto)
  return {name = proto.name, ingredients = proto.ingredients, products = proto.products,
    energy = proto.energy, categories = proto.categories}
end

---@param proto any
---@return table<string, any>
local function technology_entry(proto)
  local prerequisites = {}
  local prereqs = safe(function() return proto.prerequisites end) or {}
  for name in pairs(prereqs) do prerequisites[#prerequisites + 1] = name end
  table.sort(prerequisites)
  local unlocks = {}
  for _, effect in ipairs(safe(function() return proto.effects end) or {}) do
    if effect.type == "unlock-recipe" then unlocks[#unlocks + 1] = effect.recipe end
  end
  return {name = proto.name,
    cost = {count = safe(function() return proto.research_unit_count end),
      ingredients = safe(function() return proto.research_unit_ingredients end),
      energy = safe(function() return proto.research_unit_energy end)},
    prerequisites = prerequisites, unlocks = unlocks}
end

---@param proto any
---@return table<string, any>
local function tile_entry(proto)
  return {name = proto.name}
end

---@param proto any
---@return table<string, any>
local function fluid_entry(proto)
  return {name = proto.name,
    base_temperature = safe(function() return proto.default_temperature end),
    heat_capacity = safe(function() return proto.heat_capacity end),
    ---@diagnostic disable-next-line: undefined-field
    flow = safe(function() return proto.flow end)}
end

---@param proto any
---@return table<string, any>
local function module_entry(proto)
  return {name = proto.name,
    ---@diagnostic disable-next-line: undefined-field
    tier = safe(function() return proto.tier end),
    ---@diagnostic disable-next-line: undefined-field
    category = safe(function() return proto.category end),
    ---@diagnostic disable-next-line: undefined-field
    effect = safe(function() return proto.effect end)}
end

---@param proto any
---@return table<string, any>
local function quality_entry(proto)
  return {name = proto.name, level = safe(function() return proto.level end),
    ---@diagnostic disable-next-line: undefined-field
    order = safe(function() return proto.order end)}
end

---@param proto any
---@return table<string, any>
local function planet_entry(proto)
  return {name = proto.name,
    ---@diagnostic disable-next-line: undefined-field
    gravity = safe(function() return proto.gravity end),
    ---@diagnostic disable-next-line: undefined-field
    temperature = safe(function() return proto.temperature end),
    ---@diagnostic disable-next-line: undefined-field
    surface_properties = safe(function() return proto.surface_properties end)}
end

local builders = {
  entity = entity_entry, item = item_entry, recipe = recipe_entry,
  technology = technology_entry, tile = tile_entry, fluid = fluid_entry,
  module = module_entry, quality = quality_entry, planet = planet_entry,
}

---@param s AutomatronState
---@return table<string, any>
local function ensure_cache(s)
  local hash = mod_set_hash()
  local cache = store(s)
  if cache.hash == hash and cache.data then return cache.data end
  local data = {}
  for kind, builder in pairs(builders) do
    local ok, source = pcall(function() return prototypes[kind] end)
    if ok and source then
      local entries = {}
      for name in pairs(source) do entries[#entries + 1] = builder(source[name]) end
      table.sort(entries, function(a, b) return a.name < b.name end)
      data[kind] = entries
    end
  end
  cache.hash, cache.data = hash, data
  return data
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function game_reference(s, p)
  local kind = p.kind or "entity"
  local build = builders[kind]
  if not build then error("Unknown kind: " .. tostring(kind)) end
  local entries = ensure_cache(s)[kind] or {}
  local matched = {}
  for _, entry in ipairs(entries) do
    if not p.query or entry.name:find(p.query, 1, true) then matched[#matched + 1] = entry end
  end
  local out, offset, limit = {}, p.offset or 0, math.min(p.limit or 100, 1000)
  for i = offset + 1, math.min(offset + limit, #matched) do out[#out + 1] = matched[i] end
  return {kind = kind, entries = out, total = #matched,
    next_offset = offset + limit < #matched and offset + limit or nil}
end

return {
  game_reference = game_reference,
}
