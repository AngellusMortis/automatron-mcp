-- Chemical cells: fluid recipes compiled into rate-sized units.
-- Read-only planning: cells are records in storage, never placed.

local TICKS_PER_MINUTE = 3600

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

---@param machine string
---@return LuaEntityPrototype
local function machine_of(machine)
  local proto = prototypes.entity[machine]
  if not proto then error("Unknown machine: " .. tostring(machine)) end
  return proto
end

---@param recipe string
---@param machine string
---@return table<string, any>
local function fluid_ports(recipe, machine)
  local proto = recipe_of(recipe)
  local machine_proto = machine_of(machine)
  local inputs, outputs = {}, {}
  for _, ingredient in ipairs(proto.ingredients) do
    if ingredient.type == "fluid" then
      inputs[#inputs + 1] = {name = ingredient.name, amount = ingredient.amount or 0}
    end
  end
  for _, product in ipairs(proto.products) do
    if product.type == "fluid" then
      outputs[#outputs + 1] = {name = product.name, amount = product.amount or 0}
    end
  end
  ---@diagnostic disable-next-line: undefined-field
  local fluid_boxes = safe(function() return machine_proto.fluid_boxes end) or {}
  local connections = {}
  for _, fluidbox in ipairs(fluid_boxes) do
    for _, connection in ipairs(fluidbox.pipe_connections or {}) do
      connections[#connections + 1] = {
        direction = connection.direction or "input",
        position = connection.position or {x = 0, y = 0},
      }
    end
  end
  ---@diagnostic disable-next-line: undefined-field
  local has_boxes = safe(function() return machine_proto.fluid_boxes end) ~= nil
  local category = has_boxes and "fluidbox" or "none"
  return {
    recipe = recipe, machine = machine, inputs = inputs, outputs = outputs,
    connections = connections, category = category,
  }
end

---@param recipe LuaRecipePrototype
---@return number
local function crafts_per_minute(recipe)
  local energy = recipe.energy or 0
  if energy <= 0 then return 0 end
  return TICKS_PER_MINUTE / (energy * 60)
end

---@param s AutomatronState
---@return table<integer, table<string, any>>
local function store(s)
  s.chemical_cells = s.chemical_cells or {}
  return s.chemical_cells
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function compile_chemical_cell(s, p)
  local proto = recipe_of(assert(p.recipe, "recipe is required"))
  machine_of(assert(p.machine, "machine is required"))
  local product = assert(p.product, "product is required")
  local rate = tonumber(p.rate) or 60
  local cpm = crafts_per_minute(proto)
  local per_craft = 0.0
  for _, out in ipairs(proto.products) do
    if out.name == product then per_craft = tonumber(out.amount) or 0 end
  end
  if per_craft <= 0 then error("Recipe does not produce " .. tostring(product)) end
  local machines = math.max(1, math.ceil(rate / (cpm * per_craft)))
  local sinks = p.sinks or {}
  local byproducts = {}
  for _, out in ipairs(proto.products) do
    if out.name ~= product and out.type == "fluid" then
      byproducts[#byproducts + 1] = {name = out.name, sink = sinks[out.name] or "none"}
    end
  end
  local id = (s.chemical_cell_counter or 0) + 1
  s.chemical_cell_counter = id
  local cell = {id = id, recipe = p.recipe, machine = p.machine, product = product,
    rate = rate, machines = machines, byproducts = byproducts, tick = game.tick}
  store(s)[id] = cell
  return cell
end

---@param s AutomatronState
---@param cell_id integer
---@return table<string, any>
local function find_cell(s, cell_id)
  local cell = store(s)[cell_id]
  if not cell then error("Unknown chemical cell: " .. tostring(cell_id)) end
  return cell
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function test_chemical_cell(s, p)
  local cell = find_cell(s, assert(tonumber(p.cell_id), "cell_id is required"))
  local issues = {}
  recipe_of(cell.recipe)
  if not game.forces.player.recipes[cell.recipe].enabled then
    issues[#issues + 1] = "recipe not unlocked: " .. cell.recipe
  end
  for _, by in ipairs(cell.byproducts) do
    if by.sink == "none" then issues[#issues + 1] = "byproduct has no sink: " .. by.name end
  end
  return {cell_id = cell.id, seconds = tonumber(p.seconds) or 60, ok = #issues == 0, issues = issues}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function prepare_chemical_cell(s, p)
  local cell = find_cell(s, assert(tonumber(p.cell_id), "cell_id is required"))
  local test = test_chemical_cell(s, {cell_id = cell.id, seconds = tonumber(p.seconds) or 60})
  if not test.ok then error("cell failed its test: " .. table.concat(test.issues, "; ")) end
  local offset = p.offset or {x = 0, y = 0}
  local placements = {}
  for i = 1, cell.machines do
    placements[#placements + 1] = {name = cell.machine,
      position = {x = (offset.x or 0) + (i - 1) * 3, y = offset.y or 0}}
  end
  return {cell_id = cell.id, trial_id = tonumber(p.trial_id) or 0, ready = true, placements = placements}
end

return {
  fluid_ports = fluid_ports,
  compile_chemical_cell = compile_chemical_cell,
  test_chemical_cell = test_chemical_cell,
  prepare_chemical_cell = prepare_chemical_cell,
}
