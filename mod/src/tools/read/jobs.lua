local jobs = require("lib.jobs")
local operations = {}

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.inspect_job = function(s, p)
  return jobs.inspect_job(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.factory_history = function(s, p)
  return jobs.factory_history(s, p)
end

return {
  operations = operations,
}
