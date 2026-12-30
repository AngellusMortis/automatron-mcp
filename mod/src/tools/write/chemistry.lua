local scopes = require("lib.scopes")
local chemistry = require("lib.chemistry")
local operations = {}

local function disabled()
  if not scopes.enabled("write") then error("write scope is disabled") end
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.compile_chemical_cell = function(s, p)
  disabled()
  return chemistry.compile_chemical_cell(s, p)
end

return {
  operations = operations,
}
