-- LocalisedString tables for player-visible text. The keys live in
-- locale/en/locale.cfg; other locales fall back to English.
local M = {}

---@param key string
---@param ... any
---@return LocalisedString
M.t = function(key, ...)
  return {"automatron-mcp", key, ...}
end

return M
