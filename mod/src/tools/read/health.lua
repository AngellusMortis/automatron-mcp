-- adapted from Factorio MCP Server 1.0.3 (chengjiang, GPLv3) — idea only, no code copied
local health = require("lib.health")
local operations = {}

-- The suite checks every registered operation, so the registry is
-- handed in by control.lua after the operation groups are merged.
---@type table<string, fun(...): any>|nil
local registry = nil

---@param ops table<string, fun(...): any>
local function set_registry(ops) registry = ops end

---@param s AutomatronState
---@return HealthResult
operations.health = function(s)
  assert(registry, "health registry not set")
  return health.run(s, registry)
end

return {
  set_registry = set_registry,
  operations = operations,
}
