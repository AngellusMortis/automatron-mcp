local mod_gui = require("__core__/lualib/mod-gui")
local button_flow = require("lib.button_flow")
local scopes = require("lib.scopes")
local locale = require("lib.locale")

local PANEL, VIEW, UNAVAILABLE = "automatron_camera_panel", "automatron_camera_view", "automatron_camera_unavailable"
local PRESET, SIZE = "automatron_camera_preset", "automatron_camera_size"
local SAVE, REFRESH = "automatron_camera_save", "automatron_camera_frames"
local REMOTE, CLOSE = "automatron_camera_remote", "automatron_camera_close"
local TOOLBAR = "automatron_camera"
local BUTTON_SETTING = "automatron-mcp-camera-button"
local SCREENSHOT_PATH = "automatron_camera/latest.png"
local CHUNK_SIZE, PIXELS_PER_TILE, PNG_EDGE_PAD = 32, 32, 4
local INSET_WIDTH, INSET_HEIGHT = 384, 256
local INSET_MIN_MARGIN, INSET_EDGE_PAD = 32, 8
local SHOT_INTERVAL, REMOTE_INTERVAL = 60, 300
local REFRESH_STEP, REFRESH_WINDOW = 300, 3600 -- simulation ticks
local function refresh_caption()
  return locale.t("camera-refresh")
end
local function size_help()
  return locale.t("camera-size-help")
end
local PRESETS = {
  {name = "detail", label_key = "camera-preset-detail", zoom = 2, width = 640, height = 384},
  {name = "work", label_key = "camera-preset-work", zoom = 1, width = 960, height = 540},
  {name = "overview", label_key = "camera-preset-overview", zoom = 0.5, width = 1280, height = 720},
  {name = "survey", label_key = "camera-preset-survey", zoom = 0.2, width = 1920, height = 1080},
}
local DEFAULT_PRESET = 2
local ITEMS, PRESET_BY_NAME = {}, {}
for i, preset in ipairs(PRESETS) do
  -- A LocalisedString table passed to string.format stringifies as
  -- "Unknown key: ...", so the drop-down item is itself a table
  -- carrying the zoom and size as format parameters.
  ITEMS[i] = {"automatron-mcp." .. preset.label_key, preset.zoom, preset.width, preset.height}
  PRESET_BY_NAME[preset.name] = preset
end

local function state(s)
  -- Open sessions contain only transient UI/refresh state. Preferences and the
  -- single volunteer are keyed by the actual LuaPlayer, not a GUI element or name.
  s.camera = s.camera or {open = {}, players = {}}
  return s.camera
end

local function preferences(camera, player)
  local pref = camera.players[player.index]
  if not pref or pref.player ~= player then
    pref = {player = player, preset = DEFAULT_PRESET, size = ""}
    camera.players[player.index] = pref
  end
  return pref
end

local function panel(player)
  local frame = player and player.valid and player.gui.left[PANEL]
  return frame and frame.valid and frame or nil
end

---@return CameraState?, LuaPlayer?, LuaGuiElement?, LuaGuiElement?, CameraPreference?
local function panel_event(s, event, expected)
  local camera, element = s.camera, event.element
  if not (camera and camera.open[event.player_index] and element and element.valid
      and element.player_index == event.player_index and (not expected or expected == element.name)) then return end
  local player = game.get_player(event.player_index)
  local frame = panel(player)
  ---@diagnostic disable-next-line: need-check-nil
  if not (frame and player.connected and element == frame[element.name]) then return end
  local pref = camera.players[event.player_index]
  if pref and pref.player == player then return camera, player, frame, element, pref end
end

local function close(camera, index, player)
  if camera then camera.open[index] = nil end
  local frame = panel(player)
  if frame then frame.destroy() end
end

local function eligible_engineer(s, player)
  if not (player and player.valid and player.connected
      and player.controller_type == defines.controllers.character) then return end
  local entity = s.agent
  local kind = type(entity)
  if (kind == "userdata" or kind == "table") and entity.valid and entity.object_name == "LuaEntity"
      and entity.type == "character" and entity.unit_number and entity.unit_number ~= s.camera.dead_unit
      and entity.health and entity.health > 0 and not entity.player and not entity.associated_player
      and player.physical_surface == entity.surface and player.force == entity.force then
    return entity
  end
end

local function rectangle_visible(force, surface, position, half_width, half_height)
  for x = math.floor((position.x - half_width) / CHUNK_SIZE),
      math.floor((position.x + half_width) / CHUNK_SIZE) do
    for y = math.floor((position.y - half_height) / CHUNK_SIZE),
        math.floor((position.y + half_height) / CHUNK_SIZE) do
      if not force.is_chunk_visible(surface, {x = x, y = y}) then return false end
    end
  end
  return true
end

local function set_view_visible(frame, visible)
  local view, unavailable = frame[VIEW], frame[UNAVAILABLE]
  if view and view.valid and view.visible ~= visible then view.visible = visible end
  if unavailable and unavailable.valid and unavailable.visible == visible then unavailable.visible = not visible end
end

local function effective_inset_pixels(player, view)
  local style = view.style
  local width, height = style.maximal_width, style.maximal_height
  -- width/height are write-only. A finite upper bound (set by the fixed-size style) is essential.
  if not (width and height and width > 0 and height > 0
      and width >= style.minimal_width and height >= style.minimal_height) then return end
  local scale, display = player.display_scale, player.display_resolution
  if not (scale and scale > 0 and display) then return end
  -- At small displays hide the inset rather than pushing the controls off screen.
  if (width + 48) * scale > display.width or (height + 255) * scale > display.height then return end
  -- Factorio scales GUI dimensions with display_scale (which includes DPI). Never use a
  -- scale below 1 to *reduce* the fog check. Round pixel bounds outwards.
  scale = math.max(scale, 1)
  return math.ceil(width * scale), math.ceil(height * scale)
end

local function refresh_view(player, frame, pref, entity)
  local view = frame[VIEW]
  if not (view and view.valid) then return end
  local zoom = PRESETS[pref.preset].zoom
  if view.zoom ~= zoom then
    set_view_visible(frame, false)
    view.zoom = zoom
  end
  if not entity then set_view_visible(frame, false); return end
  local width, height = effective_inset_pixels(player, view)
  if not width or not height then set_view_visible(frame, false); return end
  ---@diagnostic disable-next-line: param-type-mismatch
  local effective_zoom = math.min(zoom, view.zoom)
  if effective_zoom <= 0 then set_view_visible(frame, false); return end
  local position, surface = entity.position, entity.surface
  local divisor = 2 * PIXELS_PER_TILE * effective_zoom
  local half_width = math.max(INSET_MIN_MARGIN, width / divisor + INSET_EDGE_PAD)
  local half_height = math.max(INSET_MIN_MARGIN, height / divisor + INSET_EDGE_PAD)
  if not rectangle_visible(player.force, surface, position, half_width, half_height) then
    set_view_visible(frame, false)
    return
  end
  -- Never attach a camera directly to the entity: automatic following could move
  -- the rendered centre before a visibility check. Use only the checked coordinates.
  if view.surface_index ~= surface.index then
    set_view_visible(frame, false)
    view.surface_index = surface.index
  end
  local previous = view.position
  if previous.x ~= position.x or previous.y ~= position.y then view.position = position end
  set_view_visible(frame, true)
end

local function open_view(camera, index)
  local player = game.get_player(index)
  local frame, pref = panel(player), camera.players[index]
  ---@diagnostic disable-next-line: need-check-nil
  if frame and player.connected and pref and pref.player == player then return player, frame, pref end
  close(camera, index, player)
end

local function remote_caption(camera, player)
  return camera.owner == player and locale.t("camera-stop-remote") or locale.t("camera-allow-remote")
end

local function parse_size(text)
  if type(text) ~= "string" or #text > 9 then return end
  local w, h = text:match("^([1-9][0-9][0-9][0-9]?)x([1-9][0-9][0-9][0-9]?)$")
  if not w then return end
  local width, height = assert(tonumber(w)), assert(tonumber(h))
  if width >= 320 and width <= 1920 and height >= 180 and height <= 1080 then return width, height end
end

local function take_shot(player, entity, pref, preset, width, height, show_entity_info)
  local tick = game.tick
  if pref.last_shot and tick - pref.last_shot < SHOT_INTERVAL then return "cooldown" end
  local position, surface = entity.position, entity.surface
  local divisor = 2 * PIXELS_PER_TILE * preset.zoom
  width, height = width or preset.width, height or preset.height
  if not rectangle_visible(player.force, surface, position,
      width / divisor + PNG_EDGE_PAD, height / divisor + PNG_EDGE_PAD) then return "not-visible" end
  pref.last_shot = tick
  if show_entity_info == nil then show_entity_info = preset.name == "detail" or preset.name == "work" end
  -- The gameplay event is deterministic; only this graphical client renders or writes.
  local ok = pcall(game.take_screenshot, {by_player = player.index, player = player.index, surface = surface.index,
    position = position, resolution = {x = width, y = height}, zoom = preset.zoom, path = SCREENSHOT_PATH,
    show_gui = false, show_entity_info = show_entity_info, show_cursor_building_preview = false,
    hide_fog = false, allow_in_replay = false, force_render = true})
  return ok and "queued" or "invalid"
end

local function local_settings(frame, pref)
  local input = frame[SIZE]
  if not input or not input.valid then return end
  local text = input.text
  local preset = PRESETS[pref.preset]
  if text == "" or text == "Auto" then return preset end
  local w, h = parse_size(text)
  if w then return preset, w, h end
end

local function stop_refresh(session, frame)
  if not session.refresh_until then return end
  session.refresh_until, session.next_shot, session.unit, session.warned = nil, nil, nil, nil
  local button = frame[REFRESH]
  if button and button.valid then button.caption = refresh_caption() end
end

local function refresh_png(session, player, frame, pref, entity)
  if not session.refresh_until then return end
  local tick = game.tick
  if not entity or entity.unit_number ~= session.unit or tick >= session.refresh_until then
    stop_refresh(session, frame)
  elseif tick >= session.next_shot then
    session.next_shot = tick + REFRESH_STEP
    local preset, w, h = local_settings(frame, pref)
    if preset then
      session.warned = nil
      take_shot(player, entity, pref, preset, w, h)
    elseif not session.warned then
      session.warned = true
      player.print(size_help())
    end
  end
end

-- The toolbar button: a sprite-button in the mod-gui button flow (the
-- top-center mod button bar), toggled when the panel is open. Idempotent:
-- re-joining or a config change must not stack buttons.
local function update_toolbar(player)
  -- The camera watches the engineer, so it goes with the player scope:
  -- off removes the button and any open panel instead of adding one.
  -- The per-player button setting hides only this player's button; the
  -- panel itself still opens via /mcp camera.
  if not scopes.enabled("player")
    or (player and player.valid and player.connected
      and player.mod_settings[BUTTON_SETTING].value == false) then
    button_flow.remove(player, TOOLBAR)
    return
  end
  if not (player and player.valid and player.connected) then return end
  local flow = mod_gui.get_button_flow(player)
  if not flow then return end
  if flow[TOOLBAR] and flow[TOOLBAR].valid then
    -- A button left behind by a panel closed elsewhere must re-sync
    -- its toggled state, not keep the stale one.
    flow[TOOLBAR].toggled = panel(player) ~= nil
    return
  end
  local button = flow.add{
    type = "sprite-button", name = TOOLBAR,
    sprite = "automatron_icon_camera",
    tooltip = locale.t("camera-toolbar-tooltip"),
  }
  button.toggled = panel(player) ~= nil
end

local function toolbar(_s, event)
  update_toolbar(game.get_player(event.player_index))
end

local function player_created(_s, event)
  update_toolbar(game.get_player(event.player_index))
end

local function toggle(s, player)
  if not scopes.enabled("player") then return end
  if not (player and player.valid and player.connected) then return end
  local camera = state(s)
  if panel(player) then
    close(camera, player.index, player)
    return
  end
  local pref = preferences(camera, player)
  local frame = player.gui.left.add{
    type = "frame", name = PANEL, caption = locale.t("camera-title"), direction = "vertical"}
  local view = frame.add{type = "camera", name = VIEW, visible = false, position = {x = 0, y = 0},
    zoom = PRESETS[pref.preset].zoom, ignored_by_interaction = true}
  view.style.width, view.style.height = INSET_WIDTH, INSET_HEIGHT
  frame.add{
    type = "label",
    name = UNAVAILABLE,
    caption = locale.t("camera-live-unavailable"),
    tooltip = locale.t("camera-live-unavailable-tooltip"),
  }
  frame.add{type = "drop-down", name = PRESET, items = ITEMS, selected_index = pref.preset,
    tooltip = locale.t("camera-preset-tooltip")}
  frame.add{type = "textfield", name = SIZE, text = pref.size, tooltip = size_help()}
  frame.add{type = "button", name = SAVE, caption = locale.t("camera-save-local"),
    tooltip = locale.t("camera-save-local-tooltip")}
  frame.add{
    type = "button",
    name = REFRESH,
    caption = refresh_caption(),
    tooltip = locale.t("camera-refresh-tooltip"),
  }
  frame.add{
    type = "button",
    name = REMOTE,
    caption = remote_caption(camera, player),
    tooltip = locale.t("camera-remote-tooltip"),
  }
  frame.add{type = "button", name = CLOSE, caption = locale.t("camera-close")}
  camera.open[player.index] = {}
  refresh_view(player, frame, pref, eligible_engineer(s, player))
  local flow = mod_gui.get_button_flow(player)
  local button = flow and flow[TOOLBAR]
  if button and button.valid then button.toggled = true end
end

local function selection_changed(s, event)
  local _, player, frame, picker, pref = panel_event(s, event, PRESET)
  if not (picker and pref and PRESETS[picker.selected_index]) then return end
  pref.preset = picker.selected_index
  refresh_view(player, frame, pref, eligible_engineer(s, player))
end

local function text_changed(s, event)
  local _, _, _, input, pref = panel_event(s, event, SIZE)
  if not (input and pref) then return end
  local text = input.text
  if text == "" or text == "Auto" then pref.size = ""
  elseif parse_size(text) then pref.size = text end
end

local function gui_click(s, event)
  if event.button ~= defines.mouse_button_type.left then return end
  -- The toolbar button lives in the mod-gui flow, outside panel_event.
  if event.element and event.element.valid and event.element.name == TOOLBAR then
    local player = game.get_player(event.player_index)
    if player and player.valid then
      toggle(s, player)
      event.element.toggled = panel(player) ~= nil
    end
    return
  end
  local camera, player, frame, element, pref = panel_event(s, event)
  if not (camera and player and element) then return end
  if element.name == CLOSE then
    close(camera, player.index, player)
    local flow = mod_gui.get_button_flow(player)
    local button = flow and flow[TOOLBAR]
    if button and button.valid then button.toggled = false end
  elseif element.name == REMOTE then
    if camera.owner == player then
      camera.owner, camera.owner_index = nil, nil
    elseif camera.owner_index then
      player.print(locale.t("camera-another-volunteer"))
    else
      camera.owner, camera.owner_index = player, player.index
    end
    element.caption = remote_caption(camera, player)
  elseif element.name == SAVE or element.name == REFRESH then
    local session = camera.open[player.index]
    if element.name == REFRESH and session.refresh_until then stop_refresh(session, frame); return end
    local preset, w, h = local_settings(frame, pref)
    if not preset then player.print(size_help()); return end
    local entity = eligible_engineer(s, player)
    if not entity then
      player.print(locale.t("camera-no-engineer"))
      return
    end
    if element.name == REFRESH then
      session.refresh_until = game.tick + REFRESH_WINDOW
      session.next_shot = game.tick + 1
      session.unit = entity.unit_number
      element.caption = locale.t("camera-stop-refresh")
      return
    end
    local status = take_shot(player, entity, pref, preset, w, h)
    if status == "queued" then
      player.print(locale.t("camera-png-requested"))
    elseif status == "not-visible" then
      player.print(locale.t("camera-not-visible"))
    elseif status == "invalid" then
      player.print(locale.t("camera-invalid"))
    end
  end
end

local function tick(s)
  local camera = s.camera
  if not camera or not next(camera.open) then return end
  -- A panel open when the scope goes off is closed, not left behind.
  if not scopes.enabled("player") then
    for index in pairs(camera.open) do close(camera, index, game.get_player(index)) end
    return
  end
  for index, session in pairs(camera.open) do
    local player, frame, pref = open_view(camera, index)
    if player then
      local entity = eligible_engineer(s, player)
      refresh_view(player, frame, pref, entity)
      refresh_png(session, player, frame, pref, entity)
    end
  end
end

local function player_changed(s, event)
  local camera = s.camera
  ---@type integer
  local index = event.player_index
  if not (camera and camera.open[index]) then return end
  local player, frame, pref = open_view(camera, index)
  if player then
    local entity = eligible_engineer(s, player)
    refresh_view(player, frame, pref, entity)
    if not entity then stop_refresh(camera.open[index], frame) end
  end
end

local function player_left(s, event)
  -- Shared by join and leave: discard the GUI/session, not consent or defaults.
  local index = event.player_index
  local player = game.get_player(index)
  close(s.camera, index, player)
  button_flow.remove(player, TOOLBAR)
end

local function player_removed(s, event)
  local camera, index = s.camera, event.player_index
  player_left(s, event)
  if not camera then return end
  camera.players[index] = nil
  if camera.owner_index == index then camera.owner, camera.owner_index = nil, nil end
end

local function entity_died(s, event)
  local camera, entity = s.camera, s.agent
  if not (camera and entity and event.entity == entity and entity.valid) then return end
  camera.dead_unit = entity.unit_number
  for index, session in pairs(camera.open) do
    local frame = panel(game.get_player(index))
    if frame then
      set_view_visible(frame, false)
      stop_refresh(session, frame)
    end
  end
end

local function configuration_changed(s)
  local camera = s.camera
  if not camera then return end
  for index in pairs(camera.open) do close(camera, index, game.get_player(index)) end
  -- A mod update can flip the scope setting; refresh every toolbar so
  -- buttons appear or disappear without a re-login.
  for _, player in pairs(game.players) do update_toolbar(player) end
end

-- A per-player button toggle applies immediately, not just on re-login.
---@param _s AutomatronState
---@param event EventData.on_runtime_mod_setting_changed
local function setting_changed(_s, event)
  if event.setting ~= BUTTON_SETTING then return end
  local player = event.player_index and game.get_player(event.player_index)
  if player then update_toolbar(player) end
end

local function parse_request(params)
  if params == nil then return true end
  if type(params) ~= "table" then return false end
  for key in next, params do
    if key ~= "preset" and key ~= "resolution" and key ~= "show_entity_info" then return false end
  end
  local name, resolution = rawget(params, "preset"), rawget(params, "resolution")
  local show_entity_info = rawget(params, "show_entity_info")
  if show_entity_info ~= nil and type(show_entity_info) ~= "boolean" then return false end
  local preset, width, height
  if name ~= nil then
    if type(name) ~= "string" or not PRESET_BY_NAME[name] then return false end
    preset = PRESET_BY_NAME[name]
  end
  if resolution ~= nil then
    width, height = parse_size(resolution)
    if not width then return false end
  end
  return true, preset, width, height, show_entity_info
end

---@class CameraShotResult
---@field status string
---@field tick integer

---@param s AutomatronState
---@param params OperationParams
---@return CameraShotResult
local function shot(s, params)
  if not scopes.enabled("player") then return {status = "disabled", tick = game.tick} end
  local shot_tick = game.tick
  local valid, preset, width, height, show_entity_info = parse_request(params)
  if not valid then return {status = "invalid", tick = shot_tick} end
  local camera = s.camera
  local player = camera and camera.owner_index and game.get_player(camera.owner_index)
  if not camera then return {status = "no-viewer", tick = shot_tick} end
  local entity = player and player == camera.owner and eligible_engineer(s, player)
  if not entity then return {status = "no-viewer", tick = shot_tick} end
  if camera.last_remote and shot_tick - camera.last_remote < REMOTE_INTERVAL then
    return {status = "cooldown", tick = shot_tick}
  end
  local pref = preferences(camera, player)
  -- Remote shots never consult a GUI draft: use the last valid persisted settings.
  if not width and not preset then width, height = parse_size(pref.size) end
  local status = take_shot(player, entity, pref, preset or PRESETS[pref.preset], width, height, show_entity_info)
  if status == "queued" then camera.last_remote = shot_tick end
  return {status = status, tick = shot_tick}
end

---@class CameraModule
---@field toggle fun(s: AutomatronState, player: LuaPlayer)
---@field toolbar fun(s: AutomatronState, event: EventData.on_player_joined_game|EventData.on_player_created)
---@field player_created fun(s: AutomatronState, event: EventData.on_player_created)
---@field selection_changed fun(s: AutomatronState, event: EventData.on_gui_selection_state_changed)
---@field text_changed fun(s: AutomatronState, event: EventData.on_gui_text_changed)
---@field gui_click fun(s: AutomatronState, event: EventData.on_gui_click)
---@field tick fun(s: AutomatronState)
---@alias PlayerChangedEvent EventData.on_player_changed_force
---| EventData.on_player_changed_surface
---| EventData.on_player_controller_changed
---| EventData.on_player_display_resolution_changed
---| EventData.on_player_display_scale_changed
---@field player_changed fun(s: AutomatronState, event: PlayerChangedEvent)
---@alias PlayerLeftEvent EventData.on_player_joined_game|EventData.on_player_left_game|EventData.on_player_removed
---@field player_left fun(s: AutomatronState, event: PlayerLeftEvent)
---@field player_removed fun(s: AutomatronState, event: EventData.on_player_removed)
---@field entity_died fun(s: AutomatronState, event: EventData.on_entity_died)
---@field configuration_changed fun(s: AutomatronState)
---@field setting_changed fun(s: AutomatronState, event: EventData.on_runtime_mod_setting_changed)
---@field shot fun(s: AutomatronState, params: OperationParams): CameraShotResult

---@type CameraModule
return {
  toolbar = toolbar,
  player_created = player_created,
  toggle = toggle,
  selection_changed = selection_changed,
  text_changed = text_changed,
  gui_click = gui_click,
  tick = tick,
  player_changed = player_changed,
  player_left = player_left,
  player_removed = player_removed,
  entity_died = entity_died,
  configuration_changed = configuration_changed,
  setting_changed = setting_changed,
  shot = shot,
}
