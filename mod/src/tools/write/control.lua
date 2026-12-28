-- adapted from Factorio MCP Server 1.0.3 (chengjiang, GPLv3) — idea only, no code copied
local control = require("lib.control")
local M = {operations = {}}

---@param _s AutomatronState
---@return SaveGameResult
M.operations.save_game = function(_s) return control.save_game() end

return M
