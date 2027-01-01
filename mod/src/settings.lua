-- Scope toggles: one runtime-global bool per MCP scope. All default on;
-- `read` cannot be disabled, so it has no setting. Disabling a scope
-- hides its MCP tools and prompts and makes its operations no-op.
data:extend({
  {
    type = "bool-setting",
    name = "automatron-snapshots",
    setting_type = "runtime-global",
    default_value = false,
    order = "z",
    localised_name = {"automatron-mcp.automatron-snapshots"},
    localised_description = {"automatron-mcp.automatron-snapshots-description"},
  },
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
  -- command (/automatron, /ask gui) when the button is hidden.
  {
    type = "bool-setting",
    name = "automatron-mcp-chat-enabled",
    setting_type = "runtime-global",
    default_value = true,
    order = "e",
    localised_name = {"automatron-mcp.automatron-mcp-chat-enabled"},
    localised_description = {"automatron-mcp.automatron-mcp-chat-enabled-description"},
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-automatron-button",
    setting_type = "runtime-per-user",
    default_value = true,
    order = "f",
    localised_name = {"automatron-mcp.automatron-mcp-automatron-button"},
    localised_description = {"automatron-mcp.automatron-mcp-automatron-button-description"},
  },
  {
    type = "bool-setting",
    name = "automatron-mcp-conversation-button",
    setting_type = "runtime-per-user",
    default_value = true,
    order = "g",
    localised_name = {"automatron-mcp.automatron-mcp-conversation-button"},
    localised_description = {"automatron-mcp.automatron-mcp-conversation-button-description"},
  },
  -- Token issuing (Phase 3): which scopes a player may request, and
  -- which players may request tokens. `read` is always granted, so
  -- it is never listed here.
  {
    type = "string-setting",
    name = "automatron-mcp-token-scopes",
    setting_type = "runtime-global",
    default_value = "admin,agent,chat,player,write",
    order = "h",
    localised_name = {"automatron-mcp.automatron-mcp-token-scopes"},
    localised_description = {"automatron-mcp.automatron-mcp-token-scopes-description"},
  },
  {
    type = "string-setting",
    name = "automatron-mcp-token-players",
    setting_type = "runtime-global",
    default_value = "",
    allow_blank = true,
    order = "i",
    localised_name = {"automatron-mcp.automatron-mcp-token-players"},
    localised_description = {"automatron-mcp.automatron-mcp-token-players-description"},
  },
})
