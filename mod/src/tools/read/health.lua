-- adapted from Factorio MCP Server 1.0.3 (chengjiang, GPLv3) — idea only, no code copied
local health = require("lib.health")
local M = {operations = {}}

-- The suite checks every registered operation, so the registry is
-- handed in by control.lua after the operation groups are merged.
---@type table<string, fun(...): any>|nil
local registry = nil

---@param ops table<string, fun(...): any>
M.set_registry = function(ops) registry = ops end

---@param s AutomatronState
---@return HealthResult
M.operations.health = function(s)
  assert(registry, "health registry not set")
  return health.run(s, registry)
end

return M
