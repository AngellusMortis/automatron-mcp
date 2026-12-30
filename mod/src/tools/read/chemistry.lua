local chemistry = require("lib.chemistry")
local operations = {}

---@param _s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.fluid_ports = function(_s, p)
  return chemistry.fluid_ports(assert(p.recipe, "recipe is required"), assert(p.machine, "machine is required"))
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.compile_chemical_cell = function(s, p)
  return chemistry.compile_chemical_cell(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.test_chemical_cell = function(s, p)
  return chemistry.test_chemical_cell(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.prepare_chemical_cell = function(s, p)
  return chemistry.prepare_chemical_cell(s, p)
end

return {
  operations = operations,
}
