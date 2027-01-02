local mod_gui = require("__core__/lualib/mod-gui")
local helpers = require("test.helpers")
local dispatch = helpers.dispatch
local automatron = require("lib.automatron")
local conversation_gui = require("lib.conversation_gui")

-- on_gui_click can't be raised through script, so clicks call the handler
-- directly; the live server test (docs/manual-testing.md) covers the
-- registered event path, including the duplicate on_gui_click registration
-- that overwrites automatron.gui_click.
local function state()
  return storage.automatron_mcp
end

local function click(element, player_index)
  automatron.gui_click(state(), {
    button = defines.mouse_button_type.left, element = element, player_index = player_index})
end

-- The panel buttons live in unnamed child flows, so a name lookup on
-- the frame misses them; search descendants instead.
local function find(frame, name)
  for _, child in ipairs(frame.children) do
    if child.name == name then return child end
    local found = find(child, name)
    if found then return found end
  end
end

-- Tests share one save, so leave no panel, volunteer or cooldown behind.
local function reset()
  local player = game.get_player(1)
  if player.gui.screen.automatron_panel then
    dispatch({player_index = 1, parameter = ""})
  end
  local auto = state().automatron
  if auto then
    auto.owner, auto.owner_index, auto.last_remote, auto.dead_unit = nil, nil, nil, nil
    auto.players[1] = nil
  end
end

local function open_panel()
  reset()
  dispatch({player_index = 1, parameter = ""})
  local frame = game.get_player(1).gui.screen.automatron_panel
  assert.is_true(frame ~= nil and frame.valid)
  return frame
end

describe("automatron", function()
  test("player scope off closes the panel and removes the toolbar button", function()
    local frame = open_panel()
    local player = game.get_player(1)
    automatron.toolbar(state(), {player_index = 1})
    local button = mod_gui.get_button_flow(player).automatron
    assert.is_true(button ~= nil and button.valid)
    settings.global["automatron-mcp-player-enabled"] = {value = false}
    automatron.tick(state())
    assert.is_nil(player.gui.screen.automatron_panel)
    assert.is_nil(state().automatron.open[1])
    automatron.toolbar(state(), {player_index = 1})
    assert.is_nil(mod_gui.get_button_flow(player).automatron)
    settings.global["automatron-mcp-player-enabled"] = {value = true}
    automatron.toolbar(state(), {player_index = 1})
    assert.is_true(mod_gui.get_button_flow(player).automatron ~= nil)
    reset()
  end)

  test("panel opens, Close closes, Allow remote shots sticks", function()
    local frame = open_panel()
    assert.is_true(state().automatron.open[1] ~= nil)
    click(find(frame, "automatron_close"), 1)
    assert.is_nil(game.get_player(1).gui.screen.automatron_panel)
    frame = open_panel()
    local remote_button = find(frame, "automatron_remote")
    click(remote_button, 1)
    assert.are.equal(state().automatron.owner_index, 1)
    assert.are.equal(remote_button.sprite, "automatron_icon_remote_on")
    -- the same request id twice must return the cached response
    local request = '{"id":"auto-shot","operation":"camera_shot","params":{"preset":"overview"}}'
    local response = dispatch({parameter = request})
    assert.are.equal(state().automatron.owner_index, 1)
    assert.is_string(response)
    assert.are.equal(dispatch({parameter = request}), response)
    reset()
  end)

  test("Allow remote shots toggles off and blocks a second volunteer", function()
    local frame = open_panel()
    local remote_button = find(frame, "automatron_remote")
    click(remote_button, 1)
    assert.are.equal(state().automatron.owner_index, 1)
    click(remote_button, 1)
    assert.is_nil(state().automatron.owner_index)
    assert.are.equal(remote_button.sprite, "automatron_icon_remote_off")
    -- another player already volunteered: clicking changes nothing
    state().automatron.owner_index = 2
    click(remote_button, 1)
    assert.are.equal(state().automatron.owner_index, 2)
    reset()
  end)

  test("preset drop-down persists", function()
    local frame = open_panel()
    local picker = find(frame, "automatron_preset")
    -- Items are LocalisedString tables, not formatted strings, so the
    -- engine resolves the zoom and size from the locale entry.
    assert.are.same(picker.items[1], {"automatron-mcp.automatron-preset-detail", "2", "640", "384"})
    assert.are.same(picker.items[2], {"automatron-mcp.automatron-preset-work", "1", "960", "540"})
    picker.selected_index = 3
    automatron.selection_changed(state(), {element = picker, player_index = 1})
    assert.are.equal(state().automatron.players[1].preset, 3)
    reset()
  end)

  test("camera_shot reports no-viewer, invalid, queued and cooldown", function()
    local frame = open_panel()
    local shot = function(params) return automatron.shot(state(), params) end
    assert.are.equal(shot({preset = "overview"}).status, "no-viewer")
    click(find(frame, "automatron_remote"), 1)
    assert.are.equal(shot({preset = "bogus"}).status, "invalid")
    assert.are.equal(shot({preset = "overview"}).status, "queued")
    assert.are.equal(shot({preset = "overview"}).status, "cooldown")
    reset()
  end)

  test("per-player button setting hides the button, command still opens", function()
    local player = game.get_player(1)
    automatron.toolbar(state(), {player_index = 1})
    conversation_gui.toolbar(state(), {player_index = 1})
    assert.is_true(mod_gui.get_button_flow(player).automatron ~= nil)
    player.mod_settings["automatron-mcp-automatron-button"] = {value = false}
    automatron.toolbar(state(), {player_index = 1})
    assert.is_nil(mod_gui.get_button_flow(player).automatron)
    -- the shared mod-gui frames stay only while the other button is
    -- present (the factorio-test harness also keeps its own button)
    assert.are.equal(#mod_gui.get_button_flow(player).children_names, 2)
    player.mod_settings["automatron-mcp-conversation-button"] = {value = false}
    conversation_gui.toolbar(state(), {player_index = 1})
    assert.are.equal(#mod_gui.get_button_flow(player).children_names, 1)
    player.mod_settings["automatron-mcp-conversation-button"] = {value = true}
    dispatch({player_index = 1, parameter = ""})
    assert.is_true(player.gui.screen.automatron_panel ~= nil)
    dispatch({player_index = 1, parameter = ""})
    assert.is_nil(player.gui.screen.automatron_panel)
    player.mod_settings["automatron-mcp-automatron-button"] = {value = true}
    automatron.toolbar(state(), {player_index = 1})
    assert.is_true(mod_gui.get_button_flow(player).automatron ~= nil)
    assert.is_true(player.gui.top.mod_gui_top_frame ~= nil)
    reset()
  end)

  test("toolbar button toggles the panel", function()
    local player = game.get_player(1)
    automatron.toolbar(state(), {player_index = 1})
    local button = mod_gui.get_button_flow(player).automatron
    assert.is_true(button ~= nil and button.valid)
    assert.is_false(button.toggled)
    automatron.gui_click(state(), {button = defines.mouse_button_type.left, element = button, player_index = 1})
    assert.is_true(player.gui.screen.automatron_panel ~= nil)
    assert.is_true(button.toggled)
    automatron.gui_click(state(), {button = defines.mouse_button_type.left, element = button, player_index = 1})
    assert.is_nil(player.gui.screen.automatron_panel)
    assert.is_false(button.toggled)
    automatron.player_left(state(), {player_index = 1})
    assert.is_nil(mod_gui.get_button_flow(player).automatron)
    reset()
  end)

  test("status section shows no data without an eligible engineer", function()
    local frame = open_panel()
    local status = frame.automatron_status_flow.automatron_status
    local status_text = frame.automatron_status_flow.automatron_status_text
    assert.is_true(status ~= nil and status.valid)
    assert.is_true(status_text ~= nil and status_text.valid)
    assert.is_false(status.visible)
    assert.is_false(status_text.visible)
    reset()
  end)

  test("status section refreshes on tick", function()
    local frame = open_panel()
    local entity = helpers.agent()
    entity.health = 100
    local status = frame.automatron_status_flow.automatron_status
    local status_text = frame.automatron_status_flow.automatron_status_text
    automatron.tick(state())
    assert.is_true(status.visible)
    assert.is_true(status_text.visible)
    entity.destroy()
    automatron.tick(state())
    assert.is_false(status.visible)
    assert.is_false(status_text.visible)
    -- respawn immediately so later tests find a live engineer
    helpers.invoke("respawn_player", {})
    reset()
  end)

  test("player leaving keeps consent, removal revokes it", function()
    local frame = open_panel()
    click(find(frame, "automatron_remote"), 1)
    automatron.player_left(state(), {player_index = 1})
    assert.is_nil(game.get_player(1).gui.screen.automatron_panel)
    assert.are.equal(state().automatron.owner_index, 1)
    automatron.player_removed(state(), {player_index = 1})
    assert.is_nil(state().automatron.owner_index)
    assert.is_nil(state().automatron.players[1])
    reset()
  end)
end)
