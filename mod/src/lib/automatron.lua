local mod_gui = require("__core__/lualib/mod-gui")
local button_flow = require("lib.button_flow")
local scopes = require("lib.scopes")
local locale = require("lib.locale")

local PANEL, VIEW, UNAVAILABLE = "automatron_panel", "automatron_view", "automatron_unavailable"
local STATUS, STATUS_TEXT, STATUS_FLOW = "automatron_status", "automatron_status_text", "automatron_status_flow"
local PRESET = "automatron_preset"
local SAVE, REFRESH = "automatron_save", "automatron_refresh"
local REMOTE, CLOSE = "automatron_remote", "automatron_close"
local TOOLBAR = "automatron"
local BUTTON_SETTING = "automatron-mcp-automatron-button"
local SCREENSHOT_PATH = "automatron/latest.png"
local CHUNK_SIZE, PIXELS_PER_TILE, PNG_EDGE_PAD = 32, 32, 4
local INSET_WIDTH, INSET_HEIGHT = 384, 256
local INSET_MIN_MARGIN, INSET_EDGE_PAD = 32, 8
local SHOT_INTERVAL, REMOTE_INTERVAL = 60, 300
local REFRESH_STEP, REFRESH_WINDOW = 300, 3600 -- simulation ticks
local PRESETS = {
  {name = "detail", label_key = "automatron-preset-detail", zoom = 2, width = 640, height = 384},
  {name = "work", label_key = "automatron-preset-work", zoom = 1, width = 960, height = 540},
  {name = "overview", label_key = "automatron-preset-overview", zoom = 0.5, width = 1280, height = 720},
  {name = "survey", label_key = "automatron-preset-survey", zoom = 0.2, width = 1920, height = 1080},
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
  s.automatron = s.automatron or {open = {}, players = {}}
  return s.automatron
end

local function preferences(automatron, player)
  local pref = automatron.players[player.index]
  if not pref or pref.player ~= player then
    pref = {player = player, preset = DEFAULT_PRESET}
    automatron.players[player.index] = pref
  end
  return pref
end

local function panel(player)
  local frame = player and player.valid and player.gui.screen[PANEL]
  return frame and frame.valid and frame or nil
end

---@return AutomatronPanelState?, LuaPlayer?, LuaGuiElement?, LuaGuiElement?, AutomatronPreference?
local function panel_event(s, event, expected)
  local automatron, element = s.automatron, event.element
  if not (automatron and automatron.open[event.player_index] and element and element.valid
      and element.player_index == event.player_index and (not expected or expected == element.name)) then return end
  local player = game.get_player(event.player_index)
  local frame = panel(player)
  -- Buttons live in child flows, not directly in the frame, so walk
  -- up the parents to confirm the element belongs to this panel.
  local owner = element.parent
  while owner and owner.valid and owner ~= frame do owner = owner.parent end
  if not (frame and player and player.valid and player.connected and owner == frame) then return end
  local pref = automatron.players[event.player_index]
  if pref and pref.player == player then return automatron, player, frame, element, pref end
end

local function close(automatron, index, player)
  if automatron then automatron.open[index] = nil end
  local frame = player and player.valid and player.gui.screen[PANEL]
  if frame and frame.valid then frame.destroy() end
end

local function eligible_engineer(s, player)
  if not (player and player.valid and player.connected
      and player.controller_type == defines.controllers.character) then return end
  local entity = s.agent
  local kind = type(entity)
  if (kind == "userdata" or kind == "table") and entity.valid and entity.object_name == "LuaEntity"
      and entity.type == "character" and entity.unit_number and entity.unit_number ~= s.automatron.dead_unit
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
  -- Never attach a view directly to the entity: automatic following could move
  -- the rendered centre before a visibility check. Use only the checked coordinates.
  if view.surface_index ~= surface.index then
    set_view_visible(frame, false)
    view.surface_index = surface.index
  end
  local previous = view.position
  if previous.x ~= position.x or previous.y ~= position.y then view.position = position end
  set_view_visible(frame, true)
end

-- The status section is read-only display: no new transient state,
-- no click handlers, and no data when there is no eligible engineer.
-- The character entity carries health; the action record in storage
-- carries the current action.
local function refresh_status(frame, entity, s)
  local flow = frame[STATUS_FLOW]
  local status, status_label = flow and flow[STATUS], flow and flow[STATUS_TEXT]
  if not (status and status.valid and status_label and status_label.valid) then return end
  if not entity or not (entity.valid and entity.health and entity.health > 0) then
    status.visible, status_label.visible = false, false
    return
  end
  local action = s.action
  local action_text = action
    and locale.t("automatron-status-action", action.type, action.status,
      action.detail and (" — " .. action.detail) or "")
    or locale.t("automatron-status-idle")
  local item_count = entity.get_main_inventory().get_item_count()
  status.value = math.min(entity.health / entity.max_health, 1)
  status_label.caption = locale.t("automatron-status", action_text, item_count)
  status.visible, status_label.visible = true, true
end

local function open_view(automatron, index)
  local player = game.get_player(index)
  local frame, pref = panel(player), automatron.players[index]
  ---@diagnostic disable-next-line: need-check-nil
  if frame and player.connected and pref and pref.player == player then return player, frame, pref end
  close(automatron, index, player)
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

local function preset_for(pref)
  return PRESETS[pref.preset]
end

local function find_button(frame, name)
  -- Buttons live in child flows, not directly in the frame.
  for _, child in ipairs(frame.children) do
    if child.name == name then return child end
    if child.type == "flow" then
      local found = find_button(child, name)
      if found then return found end
    end
  end
end

local function stop_refresh(session, frame)
  if not session.refresh_until then return end
  session.refresh_until, session.next_shot, session.unit = nil, nil, nil
  local button = find_button(frame, REFRESH)
  if button and button.valid then button.sprite = "automatron_icon_refresh_off" end
  local remote = find_button(frame, REMOTE)
  if remote and remote.valid then remote.enabled = true end
end

local function refresh_png(session, player, frame, pref, entity)
  if not session.refresh_until then return end
  local tick = game.tick
  if not entity or entity.unit_number ~= session.unit or tick >= session.refresh_until then
    stop_refresh(session, frame)
  elseif tick >= session.next_shot then
    session.next_shot = tick + REFRESH_STEP
    take_shot(player, entity, pref, preset_for(pref))
  end
end

-- The toolbar button: a sprite-button in the mod-gui button flow (the
-- top-center mod button bar), toggled when the panel is open. Idempotent:
-- re-joining or a config change must not stack buttons.
local function update_toolbar(player)
  -- The panel watches the engineer, so it goes with the player scope:
  -- off removes the button and any open panel instead of adding one.
  -- The per-player button setting hides only this player's button; the
  -- panel itself still opens via /automatron.
  if not scopes.enabled("player")
    or (player and player.valid and player.connected
      and player.mod_settings[BUTTON_SETTING].value == false) then
    button_flow.remove(player, TOOLBAR)
    return
  end
  if not (player and player.valid and player.connected) then return end
  local flow = mod_gui.get_button_flow(player)
  if not flow then return end
  -- The pre-rename button (name "automatron_camera") is a different
  -- element: remove it so it does not linger with the old tooltip.
  if flow.automatron_camera and flow.automatron_camera.valid then
    flow.automatron_camera.destroy()
  end
  if flow[TOOLBAR] and flow[TOOLBAR].valid then
    -- A button left behind by a panel closed elsewhere must re-sync
    -- its toggled state and tooltip, not keep the stale ones.
    flow[TOOLBAR].toggled = panel(player) ~= nil
    flow[TOOLBAR].tooltip = locale.t("automatron-toolbar-tooltip")
    return
  end
  local button = flow.add{
    type = "sprite-button", name = TOOLBAR,
    sprite = "automatron_icon_automatron",
    tooltip = locale.t("automatron-toolbar-tooltip"),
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
  local automatron = state(s)
  if panel(player) then
    close(automatron, player.index, player)
    return
  end
  local pref = preferences(automatron, player)
  -- drag_target only works on frames in player.gui.screen, so the
  -- panel lives there, not in player.gui.left.
  local frame = player.gui.screen.add{
    type = "frame", name = PANEL, direction = "vertical"}
  frame.force_auto_center()
  local title_flow = frame.add{type = "flow", direction = "horizontal"}
  title_flow.style.vertical_align = "center"
  local title = title_flow.add{type = "label", caption = locale.t("automatron-title"), style = "frame_title"}
  title.drag_target = frame
  local drag_widget = title_flow.add{type = "empty-widget", style = "draggable_space"}
  drag_widget.drag_target = frame
  drag_widget.style.horizontally_stretchable = true
  drag_widget.style.height = 24
  title_flow.add{type = "sprite-button", name = CLOSE, sprite = "utility/close",
    style = "frame_action_button",
    tooltip = locale.t("automatron-close-tooltip")}
  local view = frame.add{type = "camera", name = VIEW, visible = false, position = {x = 0, y = 0},
    zoom = PRESETS[pref.preset].zoom, ignored_by_interaction = true}
  view.style.width, view.style.height = INSET_WIDTH, INSET_HEIGHT
  local unavailable = frame.add{type = "label", name = UNAVAILABLE, visible = false,
    caption = locale.t("automatron-live-unavailable"),
    tooltip = locale.t("automatron-live-unavailable-tooltip")}
  unavailable.style.bottom_margin = 8
  local status_flow = frame.add{type = "flow", direction = "horizontal", name = STATUS_FLOW}
  status_flow.style.top_margin, status_flow.style.bottom_margin = 8, 8
  status_flow.style.vertical_align = "center"
  local bar = status_flow.add{type = "progressbar", name = STATUS, visible = false,
    tooltip = locale.t("automatron-status-tooltip")}
  bar.style.horizontally_stretchable = true
  bar.style.vertical_align = "center"
  -- A stretchable label splits the leftover space with the bar and its
  -- text lands mid-flow; a natural-width label sits at the right edge.
  local status_label = status_flow.add{type = "label", name = STATUS_TEXT, visible = false,
    tooltip = locale.t("automatron-status-tooltip")}
  status_label.style.vertical_align = "center"
  local bottom = frame.add{type = "flow", direction = "horizontal"}
  bottom.style.vertical_align = "center"
  bottom.add{type = "drop-down", name = PRESET, items = ITEMS, selected_index = pref.preset,
    tooltip = locale.t("automatron-preset-tooltip")}
  local actions = bottom.add{type = "flow", direction = "horizontal"}
  actions.style.horizontal_align = "right"
  actions.style.horizontally_stretchable = true
  actions.add{type = "sprite-button", name = SAVE, sprite = "automatron_icon_save",
    tooltip = locale.t("automatron-save-local-tooltip")}
  actions.add{type = "sprite-button", name = REFRESH, sprite = "automatron_icon_refresh_off",
    tooltip = locale.t("automatron-refresh-off-tooltip"),
    enabled = automatron.owner ~= player}
  actions.add{type = "sprite-button", name = REMOTE,
    sprite = automatron.owner == player and "automatron_icon_remote_on" or "automatron_icon_remote_off",
    tooltip = automatron.owner == player and locale.t("automatron-remote-on-tooltip")
      or locale.t("automatron-remote-off-tooltip")}
  automatron.open[player.index] = {}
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
  local automatron, player, frame, element, pref = panel_event(s, event)
  if not (automatron and player and element) then return end
  if element.name == CLOSE then
    close(automatron, player.index, player)
    local flow = mod_gui.get_button_flow(player)
    local button = flow and flow[TOOLBAR]
    if button and button.valid then button.toggled = false end
  elseif element.name == REMOTE then
    local session = automatron.open[player.index]
    if session and session.refresh_until then return end -- refresh is on
    if automatron.owner == player then
      automatron.owner, automatron.owner_index = nil, nil
    elseif automatron.owner_index then
      player.print(locale.t("automatron-another-volunteer"))
    else
      automatron.owner, automatron.owner_index = player, player.index
    end
    element.sprite = automatron.owner == player and "automatron_icon_remote_on" or "automatron_icon_remote_off"
    element.tooltip = automatron.owner == player and locale.t("automatron-remote-on-tooltip")
      or locale.t("automatron-remote-off-tooltip")
    local refresh_button = find_button(frame, REFRESH)
    if refresh_button and refresh_button.valid then
      refresh_button.enabled = automatron.owner ~= player
    end
  elseif element.name == SAVE or element.name == REFRESH then
    local session = automatron.open[player.index]
    if element.name == REFRESH and session.refresh_until then
      stop_refresh(session, frame)
      element.tooltip = locale.t("automatron-refresh-off-tooltip")
      local remote_button = find_button(frame, REMOTE)
      if remote_button and remote_button.valid then remote_button.enabled = true end
      return
    end
    local preset = preset_for(pref)
    local entity = eligible_engineer(s, player)
    if not entity then
      player.print(locale.t("automatron-no-engineer"))
      return
    end
    if element.name == REFRESH then
      if automatron.owner == player then return end -- remote is on
      session.refresh_until = game.tick + REFRESH_WINDOW
      session.next_shot = game.tick + 1
      session.unit = entity.unit_number
      local remote_button = find_button(frame, REMOTE)
      if remote_button and remote_button.valid then remote_button.enabled = false end
      element.sprite = "automatron_icon_refresh_on"
      element.tooltip = locale.t("automatron-refresh-on-tooltip")
      return
    end
    local status = take_shot(player, entity, pref, preset)
    if status == "queued" then
      player.print(locale.t("automatron-png-requested"))
    elseif status == "not-visible" then
      player.print(locale.t("automatron-not-visible"))
    elseif status == "invalid" then
      player.print(locale.t("automatron-invalid"))
    end
  end
end

local function tick(s)
  local automatron = s.automatron
  if not automatron or not next(automatron.open) then return end
  -- A panel open when the scope goes off is closed, not left behind.
  if not scopes.enabled("player") then
    for index in pairs(automatron.open) do close(automatron, index, game.get_player(index)) end
    return
  end
  for index, session in pairs(automatron.open) do
    local player, frame, pref = open_view(automatron, index)
    if player then
      local entity = eligible_engineer(s, player)
      refresh_view(player, frame, pref, entity)
      refresh_status(frame, entity, s)
      refresh_png(session, player, frame, pref, entity)
    end
  end
end

local function player_changed(s, event)
  local automatron = s.automatron
  ---@type integer
  local index = event.player_index
  if not (automatron and automatron.open[index]) then return end
  local player, frame, pref = open_view(automatron, index)
  if player then
    local entity = eligible_engineer(s, player)
    refresh_view(player, frame, pref, entity)
    if not entity then stop_refresh(automatron.open[index], frame) end
  end
end

local function player_left(s, event)
  -- Shared by join and leave: discard the GUI/session, not consent or defaults.
  local index = event.player_index
  local player = game.get_player(index)
  close(s.automatron, index, player)
  button_flow.remove(player, TOOLBAR)
end

local function player_removed(s, event)
  local automatron, index = s.automatron, event.player_index
  player_left(s, event)
  if not automatron then return end
  automatron.players[index] = nil
  if automatron.owner_index == index then automatron.owner, automatron.owner_index = nil, nil end
end

local function entity_died(s, event)
  local automatron, entity = s.automatron, s.agent
  if not (automatron and entity and event.entity == entity and entity.valid) then return end
  automatron.dead_unit = entity.unit_number
  for index, session in pairs(automatron.open) do
    local frame = panel(game.get_player(index))
    if frame then
      set_view_visible(frame, false)
      stop_refresh(session, frame)
    end
  end
end

local function configuration_changed(s)
  local automatron = s.automatron
  if not automatron then return end
  for index in pairs(automatron.open) do close(automatron, index, game.get_player(index)) end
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

---@class AutomatronShotResult
---@field status string
---@field tick integer

---@param s AutomatronState
---@param params OperationParams
---@return AutomatronShotResult
local function shot(s, params)
  if not scopes.enabled("player") then return {status = "disabled", tick = game.tick} end
  local shot_tick = game.tick
  local valid, preset, width, height, show_entity_info = parse_request(params)
  if not valid then return {status = "invalid", tick = shot_tick} end
  local automatron = s.automatron
  local player = automatron and automatron.owner_index and game.get_player(automatron.owner_index)
  if not automatron then return {status = "no-viewer", tick = shot_tick} end
  local entity = player and player == automatron.owner and eligible_engineer(s, player)
  if not entity then return {status = "no-viewer", tick = shot_tick} end
  if automatron.last_remote and shot_tick - automatron.last_remote < REMOTE_INTERVAL then
    return {status = "cooldown", tick = shot_tick}
  end
  local pref = preferences(automatron, player)
  local status = take_shot(player, entity, pref, preset or PRESETS[pref.preset], width, height, show_entity_info)
  if status == "queued" then automatron.last_remote = shot_tick end
  return {status = status, tick = shot_tick}
end

---@class AutomatronModule
---@field toggle fun(s: AutomatronState, player: LuaPlayer)
---@field toolbar fun(s: AutomatronState, event: EventData.on_player_joined_game|EventData.on_player_created)
---@field player_created fun(s: AutomatronState, event: EventData.on_player_created)
---@field selection_changed fun(s: AutomatronState, event: EventData.on_gui_selection_state_changed)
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
---@field shot fun(s: AutomatronState, params: OperationParams): AutomatronShotResult

---@type AutomatronModule
return {
  toolbar = toolbar,
  player_created = player_created,
  toggle = toggle,
  selection_changed = selection_changed,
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
