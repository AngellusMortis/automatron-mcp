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
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-player-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "b",
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-write-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "c",
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-conversation-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "d",
  },
})
