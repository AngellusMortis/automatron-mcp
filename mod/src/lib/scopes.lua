-- Scope toggles: read one runtime-global setting per MCP scope. `read`
-- is always enabled and has no setting. The `*_enabled` operations are
-- read-scope probes, so the MCP can always see them and hide the rest.
local queue = require("lib.queue")

local SETTINGS = {
  admin = "automatron-mcp-admin-enabled",
  player = "automatron-mcp-player-enabled",
  write = "automatron-mcp-write-enabled",
  agent = "automatron-mcp-conversation-enabled",
  chat = "automatron-mcp-chat-enabled",
}

local SETTING_SCOPES = {}
for scope, name in pairs(SETTINGS) do
  SETTING_SCOPES[name] = scope
end

local function enqueue_scope_changed(s, scope, enabled)
  queue.enqueue(s, "scopes_changed", {scope = scope, enabled = enabled})
end

---@param scope string
---@return boolean
local function enabled(scope)
  if scope == "read" then return true end
  -- agent requires chat: the conversation queue is chat.
  if scope == "agent" and not enabled("chat") then return false end
  local name = SETTINGS[scope]
  return name == nil or settings.global[name].value ~= false
end

-- Enabled non-read scope names, for `poll` to report in one round trip.
---@return string[]
local function enabled_scopes()
  local result = {}
  for scope in pairs(SETTINGS) do
    if enabled(scope) then result[#result + 1] = scope end
  end
  table.sort(result)
  return result
end

-- The operations table: probes report their scope, so the MCP can hide
-- tools and prompts without knowing the setting names.
local operations = {}
for scope in pairs(SETTINGS) do
  operations[scope .. "_enabled"] = function()
    return {enabled = enabled(scope)}
  end
end

-- A setting can only be changed by the mod that made it (or the owning
-- player), so RCON console commands cannot set it. `set_scope_enabled`
-- runs the assignment from mod context, which the `just scope` recipe
-- and the e2e tests drive through `Bridge.call`.
operations["set_scope_enabled"] = function(_, params)
  local name = SETTINGS[params.scope]
  if name == nil then
    return {ok = false, error = "unknown scope " .. tostring(params.scope)}
  end
  -- The assignment fires on_runtime_mod_setting_changed, which
  -- enqueues the message; no direct enqueue here (it would double).
  settings.global[name] = {value = params.enabled == true}
  return {ok = true}
end

-- GUI flips bypass `set_scope_enabled`, so enqueue from the setting
-- event too. `settings_changed` fires after the assignment, so the
-- value is already the new one.
---@param s AutomatronState
---@param event table<string, any> -- EventData for on_runtime_mod_setting_changed
local function on_runtime_global_setting_changed(s, event)
  local scope = SETTING_SCOPES[event.setting]
  if scope == nil then return end
  enqueue_scope_changed(s, scope, settings.global[event.setting].value ~= false)
end

return {
  enabled = enabled,
  enabled_scopes = enabled_scopes,
  operations = operations,
  on_runtime_global_setting_changed = on_runtime_global_setting_changed,
}
