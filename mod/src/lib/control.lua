local scopes = require("lib.scopes")

---@class ExecuteCommandResult
---@field ok boolean
---@field error string?

---@param p OperationParams
---@return ExecuteCommandResult
local function execute_command(p)
  if not scopes.enabled("admin") then
    return {ok = false, error = "admin scope is disabled"}
  end
  local ok, value = pcall(function()
    -- The Lua sandbox has no command table; resolve it dynamically.
    ---@diagnostic disable-next-line: undefined-global
    local processor = _G.commands
    assert(type(processor) == "table", "commands table unavailable")
    assert(type(p.name) == "string" and p.name ~= "", "command name is required")
    local handler = processor.commands[p.name]
    assert(type(handler) == "function", "unknown command: " .. p.name)
    ---@diagnostic disable-next-line: param-type-mismatch
    handler({name = p.name, parameter = p.parameter or "", player_index = nil})
  end)
  if ok then return {ok = true} end
  return {ok = false, error = tostring(value)}
end

---@class SetGameSpeedResult
---@field speed number
---@field error string?

---@param p OperationParams
---@return SetGameSpeedResult
local function set_game_speed(p)
  if not scopes.enabled("admin") then
    return {speed = game.speed, error = "admin scope is disabled"}
  end
  ---@type number
  local speed = assert(p.speed, "speed is required")
  if speed > 1000 then speed = 1000 elseif speed < 0.01 then speed = 0.01 end
  game.speed = speed
  return {speed = game.speed}
end

---@class SetTickPausedResult
---@field tick_paused boolean
---@field error string?

---@param p OperationParams
---@return SetTickPausedResult
local function set_tick_paused(p)
  if not scopes.enabled("admin") then
    return {tick_paused = game.tick_paused, error = "admin scope is disabled"}
  end
  game.tick_paused = assert(type(p.tick_paused) == "boolean", "tick_paused is required")
  return {tick_paused = game.tick_paused}
end

---@class SaveGameResult
---@field ok boolean

local function save_game()
  if not scopes.enabled("write") then return {ok = false} end
  game.server_save()
  return {ok = true}
end

return {
  execute_command = execute_command,
  set_game_speed = set_game_speed,
  set_tick_paused = set_tick_paused,
  save_game = save_game,
}
