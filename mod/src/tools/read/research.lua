local research = require("lib.research")
local operations = {}

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.research_status = function(s, p)
  return research.research_status(s, p)
end

return {
  operations = operations,
}
