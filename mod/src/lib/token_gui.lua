-- Token display GUI: a read-only text box with the minted token and
-- its expiration, shown to the requesting player only.
local locale = require("lib.locale")

local FRAME = "automatron_token_frame"
local TOKEN_BOX = "automatron_token_box"
local EXPIRATION = "automatron_token_expiration"
local CLOSE = "automatron_token_close"
local ROOT = "automatron_token"

local ACTIONS = {
  close = "close",
}

---@param player LuaPlayer
---@param token string
---@param expiration string
local function show(player, token, expiration)
  if not (player and player.valid and player.connected) then return end
  local screen = player.gui.screen
  if screen[FRAME] and screen[FRAME].valid then screen[FRAME].destroy() end
  local frame = screen.add{
    type = "frame", name = FRAME, direction = "vertical",
    caption = locale.t("token-title"),
    tags = {root = ROOT},
  }
  frame.force_auto_center()
  frame.add{type = "label", caption = locale.t("token-label")}
  local box = frame.add{type = "text-box", name = TOKEN_BOX, text = token}
  box.read_only = true
  box.word_wrap = false
  box.style.width = 560
  if box.select_all then box.select_all() end
  if box.focus then box.focus() end
  frame.add{type = "label", name = EXPIRATION, caption = locale.t("token-expiration", expiration)}
  frame.add{type = "button", name = CLOSE, caption = locale.t("token-close"),
    tags = {root = ROOT, action = ACTIONS.close}}
end

---@param _s AutomatronState
---@param event EventData.on_gui_click
local function gui_click(_s, event)
  local element = event.element
  if not (element and element.valid) then return end
  local tags = element.tags
  if not (tags and tags.root == ROOT) then return end
  if tags.action == ACTIONS.close then
    local player = game.get_player(event.player_index)
    local frame = player and player.gui.screen[FRAME]
    if frame and frame.valid then frame.destroy() end
  end
end

---@param _s AutomatronState
---@param event EventData.on_gui_closed
local function handle_closed(_s, event)
  local element = event.element
  if element and element.valid and element.name == FRAME then element.destroy() end
end

return {
  show = show,
  gui_click = gui_click,
  handle_closed = handle_closed,
}
