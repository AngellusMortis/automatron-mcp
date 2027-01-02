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
local read_metrics = require("tools.read.metrics")
local read_health = require("tools.read.health")
local read_snapshots = require("tools.read.snapshots")
local read_diagnostics = require("tools.read.diagnostics")
local read_chemistry = require("tools.read.chemistry")
local read_recipes = require("tools.read.recipes")
local read_reference = require("tools.read.reference")
local read_research = require("tools.read.research")
local read_platforms = require("tools.read.platforms")
local read_jobs = require("tools.read.jobs")
local read_regions = require("tools.read.regions")
local read_vision = require("tools.read.vision")
local chat_tools = require("tools.chat")
local snapshots = require("lib.snapshots")
local admin_control = require("tools.admin.control")
local write_control = require("tools.write.control")
local write_blueprints = require("tools.write.blueprints")
local write_plans = require("tools.write.plans")
local write_production = require("tools.write.production")
local write_trains = require("tools.write.trains")
local write_snapshots = require("tools.write.snapshots")
local write_chemistry = require("tools.write.chemistry")
local write_regions = require("tools.write.regions")
local write_jobs = require("tools.write.jobs")
local agent_conversation = require("tools.agent.conversation")
local conversation = require("lib.conversation")
local conversation_gui = require("lib.conversation_gui")
local token_gui = require("lib.token_gui")
local automatron = require("lib.automatron")
local scopes = require("lib.scopes")
local queue = require("lib.queue")
local locale = require("lib.locale")

---@class PingResult
---@field version string
---@field factorio_version string
---@field connected_players integer
---@field capabilities string[]

---@class PollResult
---@field version string
---@field factorio_version string
---@field connected_players integer
---@field capabilities string[]
---@field messages QueueMessage[]
---@field scopes string[]

---@class QueueMessage
---@field id string
---@field type string
---@field payload table<string, any>

---@class OperationParams
---@field surface string?
---@field force string?
---@field unit_number integer?
---@field name string?
---@field position MapPosition?
---@field area SimpleBoundingBox?
---@field x number?
---@field y number?
---@field within number?
---@field timeout number?
---@field seconds number?
---@field radius number?
---@field size integer?
---@field names string[]?
---@field types string[]?
---@field statuses string[]?
---@field detailed boolean?
---@field compact boolean?
---@field offset integer?
---@field limit integer?
---@field scan_cap integer?
---@field item string?
---@field count integer?
---@field quality string?
---@field recipe string?
---@field direction integer?
---@field rotate boolean?
---@field reverse boolean?
---@field underground_type string?
---@field inventory string|integer?
---@field kind string?
---@field stand_position MapPosition?
---@field label string?
---@field ref string?
---@field query string?
---@field recursive boolean?
---@field include_entities boolean?
---@field include_tiles boolean?
---@field include_trains boolean?
---@field data string?
---@field mode string?
---@field plan_id string?
---@field components PlanComponentInput[]?
---@field allow_resources boolean?
---@field step integer?
---@field train_id integer?
---@field manual_mode boolean?
---@field schedule TrainScheduleInput?
---@field go_to_station integer?
---@field station_name string?
---@field control_parameters table<string, any>? -- free-form control behavior; typed by the engine
---@field action_id string?
---@field rate number?
---@field preset string?
---@field resolution string?
---@field show_entity_info boolean?
---@field r number?
---@field g number?
---@field b number?
---@field start string?
---@field include_locked boolean?
---@field speed number?
---@field machine string?
---@field product string?
---@field sinks table<string, string>?
---@field cell_id integer?
---@field from_position MapPosition?
---@field to_position MapPosition?
---@field window string?
---@field category string?
---@field job_id integer?
---@field entities table[]?
---@field trial_id integer?
---@field targets table<string, number>?
---@field key string?
---@field value any?
---@field after integer?
---@field region string?
---@field line_id integer?
---@field route_start MapPosition?
---@field route_end MapPosition?
---@field exit_direction integer?
---@field tick_paused boolean?
---@field parameter string?
---@field id string?
---@field other_id string?
---@field username string?
---@field player string?
---@field token string?
---@field expiration string?
---@field text string?
---@field llm_ok boolean?
---@field agent string?
---@field players string[]? -- allowed player usernames for register_agent
---@field registry table<string, string[]>? -- agent -> allowed player usernames, pushed by the MCP
---@field initiative boolean?

---@class PlanComponentInput
---@field ref string
---@field position MapPosition
---@field direction integer?
---@field label string?

---@class TrainScheduleInput
---@field current integer?
---@field records ScheduleRecordInput[]?

---@class ScheduleRecordInput
---@field station string?
---@field rail integer?
---@field rail_direction integer?
---@field wait_conditions WaitConditionInput[]?
---@field temporary boolean?
---@field created_by_interrupt boolean?
---@field allows_unloading boolean?

---@class WaitConditionInput
---@field type string
---@field compare_type string?
---@field ticks integer?

---@class AgentActionRecord
---@field id string
---@field type string
---@field status string
---@field started_tick integer
---@field deadline integer
---@field detail string?
---@field finished_tick integer?
---@field goal MapPosition?
---@field within number?
---@field path (MapPosition)[]?
---@field path_index integer?
---@field path_request integer?
---@field progress MoveProgress?
---@field progress_best number?
---@field recipe string?
---@field count integer?
---@field target LuaEntity?
---@field start_count integer?
---@field require_marked boolean?

---@class AutomatronPreference
---@field player LuaPlayer
---@field preset integer

---@class AutomatronPanelState
---@field open table<integer, AutomatronSession>
---@field players table<integer, AutomatronPreference>
---@field owner LuaPlayer?
---@field owner_index integer?
---@field dead_unit integer?
---@field last_remote integer?

---@class AutomatronSession
---@field refresh_until integer?
---@field next_shot integer?
---@field unit integer?

---@class PerfWindowEntry
---@field tick integer

---@class Nameplate
---@field name string
---@field color Color

---@class AutomatronState
---@field cache table<string, string>
---@field cache_order string[]
---@field queue QueueMessage[]
---@field queue_counter integer
---@field heartbeat integer
---@field agent? LuaEntity
---@field automatron? AutomatronPanelState
---@field action? AgentActionRecord
---@field last_action? AgentActionRecord
---@field respawn_error? string
---@field respawn_tick? integer
---@field plans? table<string, PlanResult>
---@field next_plan? integer
---@field next_action? integer
---@field blueprints? LuaInventory
---@field spawned? boolean
---@field chart_tag? LuaCustomChartTag?
---@field nameplate? Nameplate
---@field perf_window? PerfWindowEntry[]
---@field conversation? ConversationStore
---@field built? table<integer, boolean> -- unit_number -> placed by the synthetic (place_entity)
---@field snapshots? table<string, SnapshotRecord[]>
---@field chat_last? table<string, integer>
---@field chemical_cells? table<integer, table<string, any>>
---@field chemical_cell_counter? integer
---@field regions? table<string, any>
---@field production_line_counter? integer
---@field snapshot_counter? integer
---@field production_samples? table<string, table<string, any>>
---@field jobs? table<integer, table<string, any>>
---@field job_counter? integer
---@field reference? table<string, any>
---@return AutomatronState
local function state()
  storage.automatron_mcp = storage.automatron_mcp or {
    cache = {}, cache_order = {}, queue = {}, queue_counter = 0, heartbeat = 0}
  return storage.automatron_mcp
end

---@type table<string, fun(...): any>
local operations = {}
-- A shutter is a server request, not a general remote.invoke operation. Only a
-- player's explicit GUI action can grant consent to render on that client.
---@diagnostic disable-next-line: assign-type-mismatch
---@type table<string, fun(...): any>
local server_only = {camera_shot = automatron.shot}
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
    "tools/read/metrics.lua", read_metrics, "tools/read/health.lua", read_health,
    "tools/read/snapshots.lua", read_snapshots,
    "tools/read/diagnostics.lua", read_diagnostics,
    "tools/read/chemistry.lua", read_chemistry,
    "tools/read/recipes.lua", read_recipes,
    "tools/read/reference.lua", read_reference,
    "tools/read/research.lua", read_research,
    "tools/read/platforms.lua", read_platforms,
    "tools/read/jobs.lua", read_jobs,
    "tools/read/regions.lua", read_regions,
    "tools/read/vision.lua", read_vision,
    "tools/chat.lua", chat_tools,
    "tools/admin/control.lua", admin_control, "tools/write/control.lua", write_control,
    "tools/write/blueprints.lua", write_blueprints, "tools/write/plans.lua", write_plans,
    "tools/write/production.lua", write_production, "tools/write/trains.lua", write_trains,
    "tools/write/snapshots.lua", write_snapshots,
    "tools/write/chemistry.lua", write_chemistry,
    "tools/write/regions.lua", write_regions,
    "tools/write/jobs.lua", write_jobs,
    "tools/agent/conversation.lua", agent_conversation, "lib/conversation.lua", conversation,
    "lib/scopes.lua", scopes,
    "lib/conversation_gui.lua", conversation_gui, "lib/automatron.lua", automatron,
    "lib/token_gui.lua", token_gui)
end
local operation_groups = {
  scopes.operations,
  player_state.operations, player_act.operations, player_lifecycle.operations,
  player_mining.operations, player_placement.operations, player_transfer.operations,
  player_configuration.operations, read_world.operations, read_attention.operations,
  read_blueprints.operations, read_plans.operations, read_production.operations,
  read_metrics.operations, read_health.operations, read_snapshots.operations,
  read_diagnostics.operations, read_chemistry.operations, read_regions.operations,
  read_recipes.operations, read_jobs.operations, read_reference.operations, read_research.operations,
  read_platforms.operations, read_vision.operations,
  chat_tools.operations,
  write_blueprints.operations, write_plans.operations, write_production.operations,
  write_trains.operations, write_snapshots.operations, write_chemistry.operations,
  write_regions.operations, write_jobs.operations, admin_control.operations, write_control.operations,
  agent_conversation.operations}
for _, group in ipairs(operation_groups) do
  for name, handler in pairs(group) do operations[name] = handler end
end
-- Reads are safe to run again, so a retried read may re-run and its
-- response never enters the cache. The choice depends only on the
-- operation name, so every peer stores the same thing.
local uncached = {}
for _, group in ipairs{
  scopes.operations,
  read_world.operations, read_attention.operations, read_blueprints.operations,
  read_plans.operations, read_production.operations, read_metrics.operations,
  read_health.operations, read_snapshots.operations, read_diagnostics.operations,
  read_chemistry.operations, read_regions.operations, read_recipes.operations,
  read_jobs.operations, read_reference.operations, read_research.operations,
  read_platforms.operations, read_vision.operations} do
  for name in pairs(group) do uncached[name] = true end
end
uncached.ping, uncached.poll, uncached.help = true, true, true
---@param s AutomatronState
---@return PingResult
operations.ping = function(s)
  s.heartbeat = game.tick
  return {version = script.active_mods[script.mod_name], factorio_version = script.active_mods.base,
          connected_players = #game.connected_players, capabilities = operations.help()}
end
-- Internal heartbeat operation: `ping` plus the pending queue. The MCP
-- drains it and acks the batch after applying; `ping` stays the
-- client-facing tool and never carries queue state.
---@param s AutomatronState
---@return PollResult
operations.poll = function(s)
  s.heartbeat = game.tick
  return {version = script.active_mods[script.mod_name], factorio_version = script.active_mods.base,
          connected_players = #game.connected_players, capabilities = operations.help(),
          scopes = scopes.enabled_scopes(),
          messages = queue.messages(s)}
end
---@param s AutomatronState
---@param params OperationParams
---@return table<string, boolean>
operations.ack = function(s, params)
  if type(params.id) == "string" then queue.ack(s, params.id) end
  return {ok = true}
end
-- Internal: the MCP pushes a minted user token back, and the mod pops
-- the GUI for the player whose username matches the request.
---@param _s AutomatronState
---@param params OperationParams
---@return table<string, boolean>
operations.return_user_token = function(_s, params)
  if type(params.username) == "string" and type(params.token) == "string"
    and type(params.expiration) == "string" then
    local player = game.get_player(params.username)
    if player then token_gui.show(player, params.token, params.expiration) end
  end
  return {ok = true}
end
operations.help = function()
  local names = {}
  for name in pairs(operations) do names[#names + 1] = name end
  for name in pairs(server_only) do names[#names + 1] = name end
  table.sort(names)
  return names
end

read_health.set_registry(operations)

-- /automatron token: enqueue a create_user_token event for the heartbeat to
-- mint. `read` is always granted and never duplicated; scopes outside
-- the allowed list are dropped.
---@param s AutomatronState
---@param player LuaPlayer
---@param args string[]
local function request_token(s, player, args)
  local allowed_raw = settings.global["automatron-mcp-token-scopes"].value or ""
  local allowed = {read = true}
  for name in (allowed_raw .. ","):gmatch("([^,]*),") do
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name ~= "" then allowed[name] = true end
  end
  local players_raw = settings.global["automatron-mcp-token-players"].value or ""
  local players = {}
  for name in (players_raw .. ","):gmatch("([^,]*),") do
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name ~= "" then players[name] = true end
  end
  if next(players) ~= nil and not players[player.name] then
    player.print(locale.t("mcp-token-not-allowed"))
    return
  end
  local requested = {}
  if args[2] == nil or args[2] == "" then
    for name in pairs(allowed) do requested[#requested + 1] = name end
    table.sort(requested)
  else
    requested[#requested + 1] = "read"
    for name in (args[2] .. ","):gmatch("([^,]*),") do
      name = name:gsub("^%s+", ""):gsub("%s+$", "")
      if name ~= "" and name ~= "read" and allowed[name] then
        requested[#requested + 1] = name
      end
    end
  end
  queue.enqueue(s, "create_user_token", {username = player.name, scopes = requested})
  player.print(locale.t("mcp-token-requested", table.concat(requested, ", ")))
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
    if args[1] == nil then automatron.toggle(state(), player)
    elseif args[1] == "token" then request_token(state(), player, args)
    elseif args[1] == "name" or args[1] == "color" then
      if not scopes.enabled("player") then
        player.print(locale.t("mcp-player-disabled"))
        return
      end
      if args[1] == "name" then
        local ok, result = pcall(player_state.operations.rename_player, state(), {name = table.concat(args, " ", 2)})
        player.print(ok and locale.t("mcp-renamed", result.name)
          or locale.t("mcp-could-not-rename", tostring(result)))
      else
        local ok, result = pcall(player_state.operations.set_player_color, state(),
          {r = tonumber(args[2]), g = tonumber(args[3]), b = tonumber(args[4])})
        player.print(ok and locale.t("mcp-color-updated")
          or locale.t("mcp-could-not-color", tostring(result)))
      end
    elseif args[1] == "health" then
      local report = read_health.operations.health(state())
      if args[2] == "json" then
        player.print(helpers.table_to_json(report))
      else
        player.print(locale.t("mcp-health", report.passed, report.total))
      end
    else
      player.print(locale.t("mcp-usage"))
    end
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
  local cached = not uncached[request.operation] and s.cache[request.id] or nil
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
  if not uncached[request.operation] then
    s.cache[request.id] = response
    s.cache_order[#s.cache_order + 1] = request.id
    if #s.cache_order > 512 then
      s.cache[table.remove(s.cache_order, 1)] = nil
    end
  end
  rcon.print(response)
  return response
end
commands.add_command("automatron", locale.t("mcp-help"), dispatch)
commands.add_command("mcp", locale.t("mcp-help"), dispatch)
-- Anyone may ask an agent; the message records who asked and which agent it
-- is destined for, so the MCP can route it to that agent's executor only.
-- A bare /ask opens the conversation panel instead of queueing a message.
local function ask(command)
  if not command.player_index then return end
  local parameter = (command.parameter or ""):match("^%s*(.-)%s*$")
  if parameter == "" then
    conversation_gui.open(state(), game.get_player(command.player_index))
    return
  end
  local agent_name, text = parameter:match("^(%S+)%s*(.*)$")
  conversation.submit(state(), command.player_index, agent_name or "", text)
end
commands.add_command("ask", locale.t("ask-help"), ask)


script.on_init(function() agent.initialize(state()) end)
script.on_configuration_changed(function()
  local s = state()
  -- entity_refs is gone, but pre-step-12 saves still carry it.
  ---@diagnostic disable-next-line: inject-field
  s.entity_refs = nil
  agent.initialize(s)
  automatron.configuration_changed(s)
  conversation_gui.configuration_changed(s)
end)
---@diagnostic disable-next-line: param-type-mismatch
script.on_event(defines.events.on_tick, function()
  local s = state()
  agent.tick(s)
  automatron.tick(s)
  conversation_gui.on_tick(s)
end)
---@diagnostic disable-next-line: param-type-mismatch
script.on_nth_tick(600, function()
  conversation.on_nth_tick(state())
end)
---@diagnostic disable-next-line: param-type-mismatch
script.on_nth_tick(60, function()
  conversation_gui.on_nth_tick(state())
end)
-- ---@diagnostic disable-next-line: param-type-mismatch
script.on_nth_tick(3600 * 60, function()
  if settings.global["automatron-snapshots"].value then
    snapshots.capture(state(), "auto", "auto")
  end
end)
---@diagnostic disable-next-line: param-type-mismatch
script.on_event(defines.events.on_entity_died, function(event)
  local s = state()
  automatron.entity_died(s, event)
  agent.entity_died(s, event)
end, {{filter = "type", type = "character"}})
---@diagnostic disable-next-line: param-type-mismatch
script.on_event(defines.events.on_script_path_request_finished, function(event)
  agent.path_finished(state(), event)
end)
-- Count crafts by item name, force-wide: research triggers are
-- force-level gates, so a human's craft advances them too. Kept in
-- storage so research_status can report progress; the hook stays
-- cheap (no trigger lookup, no pruning here).
---@param event EventData.on_player_crafted_item
local function count_crafted(event)
  local totals = storage.craft_totals or {}
  storage.craft_totals = totals
  local name = event.item_stack.name
  totals[name] = (totals[name] or 0) + event.item_stack.count
end
---@diagnostic disable-next-line: param-type-mismatch
script.on_event(defines.events.on_player_crafted_item, count_crafted)
---@diagnostic disable-next-line: param-type-mismatch
script.on_event(defines.events.on_runtime_mod_setting_changed, function(event)
  scopes.on_runtime_global_setting_changed(state(), event)
  automatron.setting_changed(state(), event)
  conversation_gui.setting_changed(state(), event)
end)

---@param events defines.events|defines.events[]|string|number
---@param handlers fun(state: AutomatronState, event: EventData)[]
local function listen(events, handlers)
  ---@diagnostic disable-next-line: param-type-mismatch, redundant-parameter
  script.on_event(events, function(event)
    for _, handler in ipairs(handlers) do handler(state(), event) end
  end)
end
local ev = defines.events
listen(ev.on_gui_click, {automatron.gui_click, conversation_gui.gui_click, token_gui.gui_click})
listen(ev.on_gui_confirmed, {conversation_gui.handle_confirmed})
listen(ev.on_gui_closed, {conversation_gui.handle_closed, token_gui.handle_closed})
listen(ev.on_gui_selection_state_changed, {automatron.selection_changed})
listen({ev.on_player_changed_force, ev.on_player_changed_surface, ev.on_player_controller_changed,
  ev.on_player_display_resolution_changed, ev.on_player_display_scale_changed}, {automatron.player_changed})
listen({ev.on_player_joined_game, ev.on_player_left_game}, {automatron.player_left, conversation_gui.player_left})
listen(ev.on_player_removed, {automatron.player_removed, conversation_gui.player_left})
listen(ev.on_player_joined_game, {conversation_gui.toolbar, automatron.toolbar})
listen(ev.on_player_created, {conversation_gui.player_created, automatron.player_created})

local interface = {
  get_agent = function() return state().agent end,
  dispatch = dispatch,
  ask = ask,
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
