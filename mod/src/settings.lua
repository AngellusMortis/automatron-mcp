-- Scope toggles: one runtime-global bool per MCP scope. All default on;
-- `read` cannot be disabled, so it has no setting. Disabling a scope
-- hides its MCP tools and prompts and makes its operations no-op.
data:extend({
  {
    type = "bool-setting",
    name = "automatron-mcp-admin-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "a",
    localised_name = {"automatron-mcp.automatron-mcp-admin-enabled"},
    localised_description = {"automatron-mcp.automatron-mcp-admin-enabled-description"},
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-player-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "b",
    localised_name = {"automatron-mcp.automatron-mcp-player-enabled"},
    localised_description = {"automatron-mcp.automatron-mcp-player-enabled-description"},
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-write-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "c",
    localised_name = {"automatron-mcp.automatron-mcp-write-enabled"},
    localised_description = {"automatron-mcp.automatron-mcp-write-enabled-description"},
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-conversation-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "d",
    localised_name = {"automatron-mcp.automatron-mcp-conversation-enabled"},
    localised_description = {"automatron-mcp.automatron-mcp-conversation-enabled-description"},
  },
  -- Per-player toolbar buttons: client-side only, so one player hiding
  -- a button never affects another. The panels stay reachable by
  -- command (/mcp camera, /ask gui) when the button is hidden.
  {
    type = "bool-setting",
    name = "automatron-mcp-camera-button",
    setting_type = "runtime-per-user",
    default_value = true,
    order = "e",
    localised_name = {"automatron-mcp.automatron-mcp-camera-button"},
    localised_description = {"automatron-mcp.automatron-mcp-camera-button-description"},
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-conversation-button",
    setting_type = "runtime-per-user",
    default_value = true,
    order = "f",
    localised_name = {"automatron-mcp.automatron-mcp-conversation-button"},
    localised_description = {"automatron-mcp.automatron-mcp-conversation-button-description"},
  },
})
