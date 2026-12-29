-- LocalisedString tables for player-visible text. The keys live in
-- locale/en/strings.cfg; other locales fall back to English.
-- Keys sit directly under the [automatron-mcp] section, so the table
-- is the dotted single-string form {"automatron-mcp.<key>"}: the
-- two-element {"automatron-mcp", key} form means a subsection, which
-- does not exist, and resolves as Unknown key.

---@param key string
---@param ... any
---@return LocalisedString
local function t(key, ...)
  return {"automatron-mcp." .. key, ...}
end

return {
  t = t,
}
