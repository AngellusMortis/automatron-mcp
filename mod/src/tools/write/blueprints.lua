local bp = require("lib.blueprints")
local world = require("lib.world")
local scopes = require("lib.scopes")
local operations = {}

local function disabled()
  if not scopes.enabled("write") then error("write scope is disabled") end
end

---@param s AutomatronState
---@param p OperationParams
---@return BlueprintRecord
operations.blueprint_import = function(s, p)
  disabled()
  local stack, index = bp.allocate(s)
  stack.set_stack("blueprint")
  local data = assert(p.data, "Blueprint string is required")
  local ok, result = pcall(stack.import_stack, data)
  if not ok or result == 1 then stack.clear() error(ok and "Invalid blueprint string" or tostring(result)) end
  return bp.metadata(stack, "stored/" .. index)
end

---@param s AutomatronState
---@param p OperationParams
---@return BlueprintRecord
operations.blueprint_capture = function(s, p)
  disabled()
  assert(p.area, "Capture area is required")
  local stack, index = bp.allocate(s)
  stack.set_stack("blueprint")
  local map = stack.create_blueprint{surface = world.surface(s, p), force = p.force or "player",
    area = p.area, always_include_tiles = p.include_tiles or false,
    include_entities = true, include_modules = true, include_station_names = true,
    include_trains = p.include_trains or false}
  stack.label = p.label or "Captured layout"
  local result = bp.metadata(stack, "stored/" .. index)
  result.captured_entities = 0
  for _ in pairs(map) do result.captured_entities = result.captured_entities + 1 end
  return result
end

return {
  operations = operations,
}
