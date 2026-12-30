local scopes = require("lib.scopes")
local regions = require("lib.regions")
local operations = {}

local function disabled()
  if not scopes.enabled("write") then error("write scope is disabled") end
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.register_region = function(s, p)
  disabled()
  return regions.register_region(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.write_memory = function(s, p)
  disabled()
  return regions.write_memory(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.compile_production_line = function(s, p)
  disabled()
  return regions.compile_production_line(s, p)
end

return {
  operations = operations,
}
