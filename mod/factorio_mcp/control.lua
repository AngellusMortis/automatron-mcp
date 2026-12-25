local agent = require("lib.agent")
local world = require("lib.world")
local blueprints = require("lib.blueprints")
local camera = require("lib.camera")

local function state()
  storage.llm = storage.llm or {cache = {}, cache_order = {}}
  return storage.llm
end

local operations = {}
-- A shutter is a server request, not a general remote.invoke operation. Only a
-- player's explicit GUI action can grant consent to render on that client.
local server_only = {camera_shot = camera.shot}
for _, group in ipairs({agent.operations, world.operations, blueprints.operations}) do
  for name, handler in pairs(group) do operations[name] = handler end
end
operations.ping = function(s)
  s.heartbeat = game.tick
  return {version = script.active_mods[script.mod_name], factorio_version = script.active_mods.base,
          connected_players = #game.connected_players, capabilities = operations.help(s)}
end
operations.help = function()
  local names = {}
  for name in pairs(operations) do names[#names + 1] = name end
  for name in pairs(server_only) do names[#names + 1] = name end
  table.sort(names)
  return names
end

local function dispatch(command)
  if command.player_index then
    local player = game.get_player(command.player_index)
    if not (player and player.valid and player.connected) then return end
    if command.parameter == "camera" then camera.toggle(state(), player)
    else player.print("Usage: /factorio_mcp camera") end
    return -- Player chat never enters the RCON JSON dispatcher.
  end
  local request = helpers.json_to_table(command.parameter or "")
  if type(request) ~= "table" or type(request.id) ~= "string" then
    rcon.print(helpers.table_to_json({ok = false, error = "Invalid request"}))
    return
  end
  local s = state()
  s.heartbeat = game.tick
  local cached = s.cache[request.id]
  if cached then rcon.print(cached) return end
  local handler = operations[request.operation] or server_only[request.operation]
  local ok, result = pcall(function()
    assert(handler, "Unknown operation: " .. tostring(request.operation))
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
end
local command_help = "Use /factorio_mcp camera to toggle your engineer camera."
commands.add_command("factorio_mcp", command_help, dispatch)
commands.add_command("llm-use", command_help, dispatch) -- Existing clients; same state and cache.

script.on_init(function() agent.initialize(state()) end)
script.on_configuration_changed(function()
  local s = state()
  agent.initialize(s)
  camera.configuration_changed(s)
end)
script.on_event(defines.events.on_tick, function()
  local s = state()
  agent.tick(s)
  camera.tick(s)
end)
script.on_event(defines.events.on_entity_died, function(event)
  local s = state()
  camera.entity_died(s, event)
  agent.entity_died(s, event)
end, {{filter = "type", type = "character"}})
script.on_event(defines.events.on_script_path_request_finished, function(event)
  agent.path_finished(state(), event)
end)

local function listen(events, handler)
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
  invoke = function(operation, params)
    assert(operations[operation], "Unknown operation")
    return operations[operation](state(), params or {})
  end
}
remote.add_interface("factorio_mcp", interface)
remote.add_interface("factorio_llm_use", interface) -- Pre-0.1.5 mod integrations.
