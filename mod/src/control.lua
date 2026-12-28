local agent = require("lib.agent")
local player_state = require("tools.player.state")
local player_act = require("tools.player.actions.act")
local player_lifecycle = require("tools.player.actions.lifecycle")
local player_mining = require("tools.player.interaction.mining")
local player_placement = require("tools.player.interaction.placement")
local player_transfer = require("tools.player.interaction.transfer")
local player_configuration = require("tools.player.interaction.configuration")
local read_world = require("tools.read.world")
local read_attention = require("tools.read.attention")
local read_blueprints = require("tools.read.blueprints")
local read_plans = require("tools.read.plans")
local read_production = require("tools.read.production")
local write_blueprints = require("tools.write.blueprints")
local write_plans = require("tools.write.plans")
local write_production = require("tools.write.production")
local camera = require("lib.camera")

---@class AutomatronState
---@field cache table<string, string>
---@field cache_order string[]
---@field heartbeat integer
---@field entity_refs? table<integer, LuaEntity>
---@field agent? table
---@field paths? table
---@field camera? table
---@field camera_shots? table
---@field camera_next_id? integer
---@return AutomatronState
local function state()
  storage.automatron_mcp = storage.automatron_mcp or {cache = {}, cache_order = {}, heartbeat = 0}
  return storage.automatron_mcp
end

---@type table<string, fun(...): any>
local operations = {}
-- A shutter is a server request, not a general remote.invoke operation. Only a
-- player's explicit GUI action can grant consent to render on that client.
---@diagnostic disable-next-line: assign-type-mismatch
---@type table<string, fun(...): any>
local server_only = {camera_shot = camera.shot}
-- Wrap every entry point with a hit counter before the registry copies
-- them, so the mod tests can report operation-level coverage (phase 4).
if script.active_mods["factorio-test"] then
  ---@diagnostic disable-next-line: unresolved-require
  require("test.coverage").install(
    "tools/player/state.lua", player_state, "tools/player/actions/act.lua", player_act,
    "tools/player/actions/lifecycle.lua", player_lifecycle, "tools/player/interaction/mining.lua", player_mining,
    "tools/player/interaction/placement.lua", player_placement,
    "tools/player/interaction/transfer.lua", player_transfer,
    "tools/player/interaction/configuration.lua", player_configuration, "tools/read/world.lua", read_world,
    "tools/read/attention.lua", read_attention, "tools/read/blueprints.lua", read_blueprints,
    "tools/read/plans.lua", read_plans, "tools/read/production.lua", read_production,
    "tools/write/blueprints.lua", write_blueprints, "tools/write/plans.lua", write_plans,
    "tools/write/production.lua", write_production, "lib/camera.lua", camera)
end
local operation_groups = {
  player_state.operations, player_act.operations, player_lifecycle.operations,
  player_mining.operations, player_placement.operations, player_transfer.operations,
  player_configuration.operations, read_world.operations, read_attention.operations,
  read_blueprints.operations, read_plans.operations, read_production.operations,
  write_blueprints.operations, write_plans.operations, write_production.operations}
for _, group in ipairs(operation_groups) do
  for name, handler in pairs(group) do operations[name] = handler end
end
operations.ping = function(s)
  s.heartbeat = game.tick
  return {version = script.active_mods[script.mod_name], factorio_version = script.active_mods.base,
          connected_players = #game.connected_players, capabilities = operations.help()}
end
operations.help = function()
  local names = {}
  for name in pairs(operations) do names[#names + 1] = name end
  for name in pairs(server_only) do names[#names + 1] = name end
  table.sort(names)
  return names
end

local function dispatch(command)
  -- Exposed on the remote interface so FactorioTest can exercise the
  -- request cache without RCON; returns the response so tests can
  -- compare two dispatches of the same request.
  if command.player_index then
    local player = game.get_player(command.player_index)
    if not (player and player.valid and player.connected) then return end
    local args = {}
    for word in (command.parameter or ""):gmatch("[^%s]+") do args[#args + 1] = word end
    if args[1] == "camera" then camera.toggle(state(), player)
    elseif args[1] == "name" then
      local ok, result = pcall(player_state.operations.rename_agent, state(), {name = table.concat(args, " ", 2)})
      player.print(ok and ("Automatron renamed to " .. result.name)
        or ("Could not rename Automatron: " .. tostring(result)))
    elseif args[1] == "color" then
      local ok, result = pcall(player_state.operations.set_agent_color, state(),
        {r = tonumber(args[2]), g = tonumber(args[3]), b = tonumber(args[4])})
      player.print(ok and "Automatron color updated"
        or ("Could not set Automatron color: " .. tostring(result)))
    else player.print("Usage: /mcp camera | /mcp name <name> | /mcp color <r> <g> <b>") end
    return -- Player chat never enters the RCON JSON dispatcher.
  end
  local request = helpers.json_to_table(command.parameter or "")
  if type(request) ~= "table" or type(request.id) ~= "string" then
    local response = helpers.table_to_json({ok = false, error = "Invalid request"})
    rcon.print(response)
    return response
  end
  local s = state()
  s.heartbeat = game.tick
  ---@type string|nil
  local cached = s.cache[request.id]
  if cached then rcon.print(cached) return cached end
  local handler = operations[request.operation] or server_only[request.operation]
  local ok, result = pcall(function()
    ---@diagnostic disable-next-line: unnecessary-assert
    assert(handler, "Unknown operation: " .. tostring(request.operation))
    -- Operations are dynamic; the registry is typed as a single signature.
    ---@diagnostic disable-next-line: redundant-parameter
    -- Missing parameters mean defaults. Do not turn an explicit false into a shot.
    local params = request.params
    if params == nil then params = {} end
    return handler(s, params)
  end)
  local encoded, response = pcall(helpers.table_to_json, {id = request.id, ok = ok, tick = game.tick,
    result = ok and result or nil, error = not ok and tostring(result) or nil})
  if not encoded then
    response = helpers.table_to_json({id = request.id, ok = false, tick = game.tick,
      error = "Result could not be serialized; inspect actual state before retrying: " .. tostring(response)})
  end
  s.cache[request.id] = response
  s.cache_order[#s.cache_order + 1] = request.id
  if #s.cache_order > 512 then
    s.cache[table.remove(s.cache_order, 1)] = nil
  end
  rcon.print(response)
  return response
end
local command_help = "Use /mcp camera to toggle your engineer camera. " ..
  "Use /mcp name <name> to rename the engineer. " ..
  "Use /mcp color <r> <g> <b> to set the engineer color (0 to 255)."
commands.add_command("mcp", command_help, dispatch)


script.on_init(function() agent.initialize(state()) end)
script.on_configuration_changed(function()
  local s = state()
  agent.initialize(s)
  camera.configuration_changed(s)
end)
---@diagnostic disable-next-line: param-type-mismatch
script.on_event(defines.events.on_tick, function()
  local s = state()
  agent.tick(s)
  camera.tick(s)
end)
---@diagnostic disable-next-line: param-type-mismatch
script.on_event(defines.events.on_entity_died, function(event)
  local s = state()
  camera.entity_died(s, event)
  agent.entity_died(s, event)
end, {{filter = "type", type = "character"}})
---@diagnostic disable-next-line: param-type-mismatch
script.on_event(defines.events.on_script_path_request_finished, function(event)
  agent.path_finished(state(), event)
end)

---@param events defines.events|defines.events[]|string|number
---@param handler fun(state: AutomatronState, event: table)
local function listen(events, handler)
  ---@diagnostic disable-next-line: param-type-mismatch, redundant-parameter
  script.on_event(events, function(event) handler(state(), event) end)
end
local ev = defines.events
listen(ev.on_gui_click, camera.gui_click)
listen(ev.on_gui_selection_state_changed, camera.selection_changed)
listen(ev.on_gui_text_changed, camera.text_changed)
listen({ev.on_player_changed_force, ev.on_player_changed_surface, ev.on_player_controller_changed,
  ev.on_player_display_resolution_changed, ev.on_player_display_scale_changed}, camera.player_changed)
listen({ev.on_player_joined_game, ev.on_player_left_game}, camera.player_left)
listen(ev.on_player_removed, camera.player_removed)

local interface = {
  get_agent = function() return state().agent end,
  dispatch = dispatch,
  invoke = function(operation, params)
    ---@diagnostic disable-next-line: unnecessary-assert
    assert(operations[operation], "Unknown operation")
    ---@diagnostic disable-next-line: redundant-parameter
    return operations[operation](state(), params or {})
  end
}
---@diagnostic disable-next-line: param-type-mismatch
remote.add_interface("automatron-mcp", interface)

-- FactorioTest mod tests (phase 3): register the tests only when the
-- factorio-test mod is present, so production runs are unaffected.
if script.active_mods["factorio-test"] then
  ---@diagnostic disable-next-line: unresolved-require
  local coverage = require("test.coverage")
  ---@diagnostic disable-next-line: unresolved-require
  require("__factorio-test__/init")({"test/main"}, {load_luassert = true,
    after_test_run = function() coverage.flush() end})
end
