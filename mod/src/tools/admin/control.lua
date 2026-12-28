-- adapted from Factorio MCP Server 1.0.3 (chengjiang, GPLv3) — idea only, no code copied
local control = require("lib.control")
local M = {operations = {}}

---@param _s AutomatronState
---@param p OperationParams
---@return ExecuteCommandResult
M.operations.execute_command = function(_s, p) return control.execute_command(p) end

---@param _s AutomatronState
---@param p OperationParams
---@return SetGameSpeedResult
M.operations.set_game_speed = function(_s, p) return control.set_game_speed(p) end

---@param _s AutomatronState
---@param p OperationParams
---@return SetTickPausedResult
M.operations.set_tick_paused = function(_s, p) return control.set_tick_paused(p) end

return M
