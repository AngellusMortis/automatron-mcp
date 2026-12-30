local scopes = require("lib.scopes")
local snapshots = require("lib.snapshots")
local operations = {}

local function disabled()
  if not scopes.enabled("write") then error("write scope is disabled") end
end

---@param s AutomatronState
---@param p OperationParams
---@return SnapshotRecord
operations.snapshot_create = function(s, p)
  disabled()
  return snapshots.capture(s, p.label, "manual")
end

return {
  operations = operations,
}
