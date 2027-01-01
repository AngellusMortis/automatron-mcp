-- GUI idioms: the mod-gui button flow, event
-- handlers for the toolbar, tags for click dispatch, force_auto_center.
local mod_gui = require("__core__/lualib/mod-gui")
local button_flow = require("lib.button_flow")
local conversation = require("lib.conversation")
local scopes = require("lib.scopes")
local locale = require("lib.locale")

local ROOT = "conversation"
local BUTTON_SETTING = "automatron-mcp-conversation-button"
local FRAME = "automatron_conversation_frame"
local STATUS = "automatron_conversation_status"
local HISTORY = "automatron_conversation_history"
local INPUT = "automatron_conversation_input"
local AGENT_PICKER = "automatron_conversation_agent"
local SEND = "automatron_conversation_send"
local COPY = "automatron_conversation_copy"
local ROW = "automatron_conversation_row"
local LOG_FRAME = "automatron_conversation_log_frame"
local LOG_BOX = "automatron_conversation_log_box"
local LOG_CLOSE = "automatron_conversation_log_close"
local CLOSE = "automatron_conversation_close"

local ACTIONS = {
  toolbar = "toolbar",
  close = "close",
  log_close = "log_close",
  copy = "copy",
  send = "send",
}

local STATE_KEYS = {
  received = "conversation-state-received",
  thinking = "conversation-state-thinking",
  answered = "conversation-state-answered",
  expired = "conversation-state-expired",
  offline = "conversation-state-offline",
}
local function state_label(state)
  local key = STATE_KEYS[state]
  return key and locale.t(key) or state
end

local function frame_for(player)
  local frame = player and player.valid and player.gui.screen[FRAME]
  return frame and frame.valid and frame or nil
end

-- The MCP pushes the agent registry on conversation_poll; an agent absent
-- from it, or with an empty list, may be used by every player.
---@param conv ConversationStore
---@param player LuaPlayer
---@param agent string
---@return boolean
local function allowed(conv, player, agent)
  local usernames = conv.agent_players and conv.agent_players[agent]
  if type(usernames) ~= "table" or #usernames == 0 then return true end
  for _, username in ipairs(usernames) do
    if username == player.name then return true end
  end
  return false
end

---@param conv ConversationStore
---@param player LuaPlayer
---@return string[]
local function available_agents(conv, player)
  local names = {}
  if conv.agent_players then
    for agent in pairs(conv.agent_players) do
      if allowed(conv, player, agent) then names[#names + 1] = agent end
    end
  end
  table.sort(names)
  return names
end

local function line(parent, caption)
  local label = parent.add{type = "label", caption = caption}
  label.style.single_line = false
  label.style.maximal_width = 420
  return label
end

local function shown_state(conv, message, agent)
  if (message.state == "received" or message.state == "thinking")
    and conversation.is_offline(conv, agent) then
    return "offline"
  end
  return message.state
end

local function render(frame, conv, player)
  local status = frame[STATUS]
  local history = frame[HISTORY]
  if not (status and history) then return end
  local agents = available_agents(conv, player)
  if #agents == 0 then
    status.caption = locale.t("conversation-no-agents")
  else
    local offline = {}
    for _, agent in ipairs(agents) do
      if conversation.is_offline(conv, agent) then offline[#offline + 1] = agent end
    end
    status.caption = #offline == 0
      and locale.t("conversation-online")
      or locale.t("conversation-offline", table.concat(offline, ", "))
  end
  history.clear()
  for _, message in ipairs(conv.messages) do
    if message.player_index == player.index and allowed(conv, player, message.agent) then
      line(history, locale.t("conversation-you", message.text, state_label(shown_state(conv, message, message.agent))))
      if message.reply then line(history, locale.t("conversation-agent", message.agent, message.reply)) end
    end
  end
  history.scroll_to_bottom()
  -- Factorio wraps multi-line labels on a later layout pass; scroll again after it settles.
  conv.scroll_at = game.tick + 2
end

-- The toolbar button: a sprite-button in the mod-gui button flow (the
-- top-center mod button bar), toggled when the panel is open. Idempotent:
-- re-joining or a config change must not stack buttons.
---@param player LuaPlayer?
local function update_toolbar(player)
  -- The per-player button setting hides only this player's button; the
  -- panel itself still opens via /ask. Destroy an existing button
  -- so flipping the setting off removes it, not just skips re-adding.
  if not scopes.enabled("agent")
    or (player and player.valid and player.connected
      and player.mod_settings[BUTTON_SETTING].value == false) then
    button_flow.remove(player, ROOT)
    return
  end
  if not (player and player.valid and player.connected) then return end
  local flow = mod_gui.get_button_flow(player)
  if not flow then return end
  -- Pre-rename button: named "automatron" with conversation tags,
  -- so it lingers with the wrong click handler. The automatron
  -- button shares the name but has no tags.
  if flow.automatron and flow.automatron.valid
    and flow.automatron.tags and flow.automatron.tags.root then
    flow.automatron.destroy()
  end
  if flow[ROOT] and flow[ROOT].valid then return end
  local button = flow.add{
    type = "sprite-button", name = ROOT,
    sprite = "automatron_icon_conversation",
    tooltip = locale.t("conversation-toolbar-tooltip"),
    tags = {root = ROOT, action = ACTIONS.toolbar},
  }
  button.toggled = frame_for(player) ~= nil
end

local function toolbar(_s, event)
  update_toolbar(game.get_player(event.player_index))
end

local function player_created(_s, event)
  update_toolbar(game.get_player(event.player_index))
end

local function close(_s, player_index)
  local player = game.get_player(player_index)
  if not (player and player.valid) then return end
  local frame = frame_for(player)
  if frame then
    if player.opened == frame then player.opened = nil end
    frame.destroy()
  end
  local button = mod_gui.get_button_flow(player)[ROOT]
  if button and button.valid then button.toggled = false end
end

local function signature(conv)
  local parts = {}
  for _, message in ipairs(conv.messages) do parts[#parts + 1] = message.id .. message.state end
  return table.concat(parts, ",")
end

-- Redraw open panels only when something visible changed, so the history
-- does not lose its scroll position and typed text is left alone.
local function open(s, player)
  if not scopes.enabled("agent") then return end
  if not (player and player.valid and player.connected) then return end
  if frame_for(player) then
    close(s, player.index)
    return
  end
  local conv = conversation.store(s)
  local frame = player.gui.screen.add{
    type = "frame", name = FRAME, direction = "vertical",
    tags = {root = ROOT},
  }
  frame.force_auto_center()
  -- Check in case another mod destroyed the GUI upon setting player.opened.
  player.opened = frame
  if not frame.valid then return end
  local title_flow = frame.add{type = "flow", direction = "horizontal"}
  title_flow.style.vertical_align = "center"
  title_flow.drag_target = frame
  local title = title_flow.add{type = "label", caption = locale.t("conversation-title"), style = "frame_title"}
  title.drag_target = frame
  local drag_widget = title_flow.add{type = "empty-widget", style = "draggable_space"}
  drag_widget.drag_target = frame
  drag_widget.style.horizontally_stretchable = true
  drag_widget.style.height = 24
  title_flow.add{type = "sprite-button", name = CLOSE, sprite = "utility/close",
    style = "frame_action_button",
    tooltip = locale.t("conversation-close-tooltip"),
    tags = {root = ROOT, action = ACTIONS.close}}
  frame.add{type = "label", name = STATUS, caption = ""}
  local history = frame.add{type = "scroll-pane", name = HISTORY, direction = "vertical"}
  history.style.height = 380
  history.style.minimal_width = 400
  local row = frame.add{type = "flow", name = ROW, direction = "horizontal"}
  local agents = available_agents(conv, player)
  local picker = row.add{type = "drop-down", name = AGENT_PICKER,
    items = #agents > 0 and agents or {locale.t("conversation-no-agents-placeholder")},
    tooltip = locale.t("conversation-prompt-which-agent")}
  if #agents > 0 then picker.selected_index = 1 end
  local input = row.add{type = "textfield", name = INPUT, tooltip = locale.t("conversation-prompt-question")}
  input.style.width = 240
  row.add{type = "button", name = SEND, caption = locale.t("conversation-send"),
    tags = {root = ROOT, action = ACTIONS.send}}
  row.add{type = "button", name = COPY, caption = locale.t("conversation-copy-log"),
    tooltip = locale.t("conversation-copy-log-tooltip"),
    tags = {root = ROOT, action = ACTIONS.copy}}
  render(frame, conv, player)
  local button = mod_gui.get_button_flow(player)[ROOT]
  if button and button.valid then button.toggled = true end
end

local function refresh(s)
  local conv = conversation.store(s)
  local current = signature(conv)
  if current == conv.shown then return end
  conv.shown = current
  for _, player in pairs(game.connected_players) do
    local frame = frame_for(player)
    if frame then render(frame, conv, player) end
  end
end

local function send_from_field(s, player_index, input, picker)
  if not (input and picker) then return end
  local agent = picker.items[picker.selected_index]
  if type(agent) ~= "string" or agent == locale.t("conversation-no-agents-placeholder") then return end
  if conversation.submit(s, player_index, agent, input.text) then input.text = "" end
end

local function format_log(conv, player)
  local lines = {}
  for _, message in ipairs(conv.messages) do
    if message.player_index == player.index and allowed(conv, player, message.agent) then
      local shown = state_label(shown_state(conv, message, message.agent))
      lines[#lines + 1] = locale.t("conversation-you", message.text, shown)
      if message.reply then lines[#lines + 1] = locale.t("conversation-agent", message.agent, message.reply) end
    end
  end
  return table.concat(lines, "\n")
end

local function open_log_popup(s, player)
  local screen = player.gui.screen
  if screen[LOG_FRAME] and screen[LOG_FRAME].valid then screen[LOG_FRAME].destroy() end
  local frame = screen.add{
    type = "frame", name = LOG_FRAME,
    caption = locale.t("conversation-log-title"), direction = "vertical",
    tags = {root = ROOT},
  }
  frame.force_auto_center()
  local box = frame.add{
    type = "text-box", name = LOG_BOX,
    text = format_log(conversation.store(s), player),
  }
  box.read_only = true
  box.word_wrap = true
  box.style.width = 560
  box.style.height = 360
  if box.select_all then box.select_all() end
  if box.focus then box.focus() end
  frame.add{type = "sprite-button", name = LOG_CLOSE, sprite = "utility/close",
    style = "frame_action_button",
    tooltip = locale.t("conversation-close-tooltip"),
    tags = {root = ROOT, action = ACTIONS.log_close}}
end

local function gui_click(s, event)
  local element = event.element
  if not (element and element.valid) then return end
  local tags = element.tags
  if not (tags and tags.root == ROOT) then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local action = tags.action
  if action == ACTIONS.toolbar then
    open(s, player)
  elseif action == ACTIONS.close then
    close(s, event.player_index)
  elseif action == ACTIONS.log_close then
    local log = player.gui.screen[LOG_FRAME]
    if log and log.valid then log.destroy() end
  elseif action == ACTIONS.copy then
    open_log_popup(s, player)
  elseif action == ACTIONS.send then
    local frame = frame_for(player)
    local row = frame and frame[ROW]
    if row then
      send_from_field(s, event.player_index, row[INPUT], row[AGENT_PICKER])
    end
  end
end

local function handle_confirmed(s, event)
  local element = event.element
  if not (element and element.valid and element.name == INPUT) then return end
  local frame = frame_for(game.get_player(event.player_index))
  local row = frame and frame[ROW]
  if row then send_from_field(s, event.player_index, element, row[AGENT_PICKER]) end
end

local function handle_closed(event)
  local element = event.element
  if element and element.valid and element.name == FRAME then element.destroy() end
end

local function on_tick(s)
  local conv = s.conversation
  if not (conv and conv.scroll_at and game.tick >= conv.scroll_at) then return end
  conv.scroll_at = nil
  for _, player in pairs(game.connected_players) do
    local frame = frame_for(player)
    local history = frame and frame[HISTORY]
    if history then history.scroll_to_bottom() end
  end
end

local function on_nth_tick(s)
  refresh(s)
end

local function player_left(s, event)
  close(s, event.player_index)
  button_flow.remove(game.get_player(event.player_index), ROOT)
end

local function configuration_changed(_s)
  for _, player in pairs(game.players) do
    local frame = frame_for(player)
    if frame then
      if player.opened == frame then player.opened = nil end
      frame.destroy()
    end
    update_toolbar(player)
  end
end

-- A per-player button toggle applies immediately, not just on re-login.
---@param _s AutomatronState
---@param event EventData.on_runtime_mod_setting_changed
local function setting_changed(_s, event)
  if event.setting ~= BUTTON_SETTING then return end
  local player = event.player_index and game.get_player(event.player_index)
  if player then update_toolbar(player) end
end

return {
  toolbar = toolbar,
  player_created = player_created,
  open = open,
  close = close,
  refresh = refresh,
  gui_click = gui_click,
  handle_confirmed = handle_confirmed,
  handle_closed = handle_closed,
  on_tick = on_tick,
  on_nth_tick = on_nth_tick,
  player_left = player_left,
  configuration_changed = configuration_changed,
  setting_changed = setting_changed,
}
