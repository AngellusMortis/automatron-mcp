local jobs = require("lib.jobs")
local scopes = require("lib.scopes")
local operations = {}

local function guard()
  if not scopes.enabled("write") then error("write scope is disabled") end
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.make_blueprint = function(s, p)
  guard()
  return jobs.make_blueprint(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.prepare_blueprint = function(s, p)
  guard()
  return jobs.prepare_blueprint(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.deploy_ghosts = function(s, p)
  guard()
  return jobs.deploy_ghosts(s, p)
end

return {
  operations = operations,
}
