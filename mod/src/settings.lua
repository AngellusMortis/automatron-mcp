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
    localised_name = {"automatron-mcp", "automatron-mcp-admin-enabled"},
    localised_description = {"automatron-mcp", "automatron-mcp-admin-enabled-description"},
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-player-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "b",
    localised_name = {"automatron-mcp", "automatron-mcp-player-enabled"},
    localised_description = {"automatron-mcp", "automatron-mcp-player-enabled-description"},
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-write-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "c",
    localised_name = {"automatron-mcp", "automatron-mcp-write-enabled"},
    localised_description = {"automatron-mcp", "automatron-mcp-write-enabled-description"},
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-conversation-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "d",
    localised_name = {"automatron-mcp", "automatron-mcp-conversation-enabled"},
    localised_description = {"automatron-mcp", "automatron-mcp-conversation-enabled-description"},
  },
})
