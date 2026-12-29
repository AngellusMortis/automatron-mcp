-- adapted from Factorio MCP Server 1.0.3 (chengjiang, GPLv3) — idea only, no code copied
local control = require("lib.control")
local operations = {}

---@param _s AutomatronState
---@return SaveGameResult
operations.save_game = function(_s) return control.save_game() end

return {
  operations = operations,
}
