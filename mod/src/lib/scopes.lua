-- Scope toggles: read one runtime-global setting per MCP scope. `read`
-- is always enabled and has no setting. The `*_enabled` operations are
-- read-scope probes, so the MCP can always see them and hide the rest.
local M = {}

local SETTINGS = {
  admin = "automatron-mcp-admin-enabled",
  player = "automatron-mcp-player-enabled",
  write = "automatron-mcp-write-enabled",
  agent = "automatron-mcp-conversation-enabled",
}

---@param scope string
---@return boolean
M.enabled = function(scope)
  if scope == "read" then return true end
  local name = SETTINGS[scope]
  return name == nil or settings.global[name].value ~= false
end

-- The operations table: probes report their scope, so the MCP can hide
-- tools and prompts without knowing the setting names.
M.operations = {}
for scope, name in pairs(SETTINGS) do
  M.operations[scope .. "_enabled"] = function()
    return {enabled = settings.global[name].value ~= false}
  end
end

return M
