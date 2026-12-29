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

-- A setting can only be changed by the mod that made it (or the owning
-- player), so RCON console commands cannot set it. `set_scope_enabled`
-- runs the assignment from mod context, which the `just scope` recipe
-- and the e2e tests drive through `Bridge.call`.
M.operations["set_scope_enabled"] = function(_, params)
  local name = SETTINGS[params.scope]
  if name == nil then
    return {ok = false, error = "unknown scope " .. tostring(params.scope)}
  end
  settings.global[name] = {value = params.enabled == true}
  return {ok = true}
end

return M
