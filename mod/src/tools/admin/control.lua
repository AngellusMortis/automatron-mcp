-- adapted from Factorio MCP Server 1.0.3 (chengjiang, GPLv3) — idea only, no code copied
local control = require("lib.control")
local operations = {}

---@param _s AutomatronState
---@param p OperationParams
---@return ExecuteCommandResult
operations.execute_command = function(_s, p) return control.execute_command(p) end

---@param _s AutomatronState
---@param p OperationParams
---@return SetGameSpeedResult
operations.set_game_speed = function(_s, p) return control.set_game_speed(p) end

---@param _s AutomatronState
---@param p OperationParams
---@return SetTickPausedResult
operations.set_tick_paused = function(_s, p) return control.set_tick_paused(p) end

return {
  operations = operations,
}
