local reference = require("lib.reference")
local operations = {}

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.game_reference = function(s, p)
  return reference.game_reference(s, p)
end

return {
  operations = operations,
}
