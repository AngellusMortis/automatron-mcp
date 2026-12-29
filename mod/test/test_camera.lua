local mod_gui = require("__core__/lualib/mod-gui")
local helpers = require("test.helpers")
local dispatch = helpers.dispatch
local camera = require("lib.camera")
local conversation_gui = require("lib.conversation_gui")

-- on_gui_click can't be raised through script, so clicks call the handler
-- directly; the live server test (docs/manual-testing.md) covers the
-- registered event path, including the duplicate on_gui_click registration
-- that overwrites camera.gui_click.
local function state()
  return storage.automatron_mcp
end

local function click(element, player_index)
  camera.gui_click(state(), {
    button = defines.mouse_button_type.left, element = element, player_index = player_index})
end

-- Tests share one save, so leave no panel, volunteer or cooldown behind.
local function reset()
  local player = game.get_player(1)
  if player.gui.left.automatron_camera_panel then
    dispatch({player_index = 1, parameter = "camera"})
  end
  local cam = state().camera
  if cam then
    cam.owner, cam.owner_index, cam.last_remote, cam.dead_unit = nil, nil, nil, nil
    cam.players[1] = nil
  end
end

local function open_panel()
  reset()
  dispatch({player_index = 1, parameter = "camera"})
  local frame = game.get_player(1).gui.left.automatron_camera_panel
  assert.is_true(frame ~= nil and frame.valid)
  return frame
end

describe("camera", function()
  test("player scope off closes the panel and removes the toolbar button", function()
    local frame = open_panel()
    local player = game.get_player(1)
    camera.toolbar(state(), {player_index = 1})
    local button = mod_gui.get_button_flow(player).automatron_camera
    assert.is_true(button ~= nil and button.valid)
    settings.global["automatron-mcp-player-enabled"] = {value = false}
    camera.tick(state())
    assert.is_nil(player.gui.left.automatron_camera_panel)
    assert.is_nil(state().camera.open[1])
    camera.toolbar(state(), {player_index = 1})
    assert.is_nil(mod_gui.get_button_flow(player).automatron_camera)
    settings.global["automatron-mcp-player-enabled"] = {value = true}
    camera.toolbar(state(), {player_index = 1})
    assert.is_true(mod_gui.get_button_flow(player).automatron_camera ~= nil)
    reset()
  end)

  test("panel opens, Close closes, Allow remote shots sticks", function()
    local frame = open_panel()
    assert.is_true(state().camera.open[1] ~= nil)
    click(frame.automatron_camera_close, 1)
    assert.is_nil(game.get_player(1).gui.left.automatron_camera_panel)
    frame = open_panel()
    local remote_button = frame.automatron_camera_remote
    click(remote_button, 1)
    assert.are.equal(state().camera.owner_index, 1)
    assert.are.same(remote_button.caption, {"automatron-mcp.camera-stop-remote"})
    -- the same request id twice must return the cached response
    local request = '{"id":"cam-shot","operation":"camera_shot","params":{"preset":"overview"}}'
    local response = dispatch({parameter = request})
    assert.are.equal(state().camera.owner_index, 1)
    assert.is_string(response)
    assert.are.equal(dispatch({parameter = request}), response)
    reset()
  end)

  test("Allow remote shots toggles off and blocks a second volunteer", function()
    local frame = open_panel()
    local remote_button = frame.automatron_camera_remote
    click(remote_button, 1)
    assert.are.equal(state().camera.owner_index, 1)
    click(remote_button, 1)
    assert.is_nil(state().camera.owner_index)
    assert.are.same(remote_button.caption, {"automatron-mcp.camera-allow-remote"})
    -- another player already volunteered: clicking changes nothing
    state().camera.owner_index = 2
    click(remote_button, 1)
    assert.are.equal(state().camera.owner_index, 2)
    reset()
  end)

  test("preset drop-down and size textfield persist", function()
    local frame = open_panel()
    local picker = frame.automatron_camera_preset
    -- Items are LocalisedString tables, not formatted strings, so the
    -- engine resolves the zoom and size from the locale entry.
    assert.are.same(picker.items[1], {"automatron-mcp.camera-preset-detail", "2", "640", "384"})
    assert.are.same(picker.items[2], {"automatron-mcp.camera-preset-work", "1", "960", "540"})
    picker.selected_index = 3
    camera.selection_changed(state(), {element = picker, player_index = 1})
    assert.are.equal(state().camera.players[1].preset, 3)
    local input = frame.automatron_camera_size
    input.text = "640x384"
    camera.text_changed(state(), {element = input, player_index = 1})
    assert.are.equal(state().camera.players[1].size, "640x384")
    input.text = "9999x9999"
    camera.text_changed(state(), {element = input, player_index = 1})
    assert.are.equal(state().camera.players[1].size, "640x384")
    input.text = ""
    camera.text_changed(state(), {element = input, player_index = 1})
    assert.are.equal(state().camera.players[1].size, "")
    reset()
  end)

  test("camera_shot reports no-viewer, invalid, queued and cooldown", function()
    local frame = open_panel()
    local shot = function(params) return camera.shot(state(), params) end
    assert.are.equal(shot({preset = "overview"}).status, "no-viewer")
    click(frame.automatron_camera_remote, 1)
    assert.are.equal(shot({preset = "bogus"}).status, "invalid")
    assert.are.equal(shot({preset = "overview"}).status, "queued")
    assert.are.equal(shot({preset = "overview"}).status, "cooldown")
    reset()
  end)

  test("per-player button setting hides the button, command still opens", function()
    local player = game.get_player(1)
    camera.toolbar(state(), {player_index = 1})
    conversation_gui.toolbar(state(), {player_index = 1})
    assert.is_true(mod_gui.get_button_flow(player).automatron_camera ~= nil)
    player.mod_settings["automatron-mcp-camera-button"] = {value = false}
    camera.toolbar(state(), {player_index = 1})
    assert.is_nil(mod_gui.get_button_flow(player).automatron_camera)
    -- the shared mod-gui frames stay only while the other button is
    -- present (the factorio-test harness also keeps its own button)
    assert.are.equal(#mod_gui.get_button_flow(player).children_names, 2)
    player.mod_settings["automatron-mcp-conversation-button"] = {value = false}
    conversation_gui.toolbar(state(), {player_index = 1})
    assert.are.equal(#mod_gui.get_button_flow(player).children_names, 1)
    player.mod_settings["automatron-mcp-conversation-button"] = {value = true}
    dispatch({player_index = 1, parameter = "camera"})
    assert.is_true(player.gui.left.automatron_camera_panel ~= nil)
    dispatch({player_index = 1, parameter = "camera"})
    assert.is_nil(player.gui.left.automatron_camera_panel)
    player.mod_settings["automatron-mcp-camera-button"] = {value = true}
    camera.toolbar(state(), {player_index = 1})
    assert.is_true(mod_gui.get_button_flow(player).automatron_camera ~= nil)
    assert.is_true(player.gui.top.mod_gui_top_frame ~= nil)
    reset()
  end)

  test("toolbar button toggles the panel", function()
    local player = game.get_player(1)
    camera.toolbar(state(), {player_index = 1})
    local button = mod_gui.get_button_flow(player).automatron_camera
    assert.is_true(button ~= nil and button.valid)
    assert.is_false(button.toggled)
    camera.gui_click(state(), {button = defines.mouse_button_type.left, element = button, player_index = 1})
    assert.is_true(player.gui.left.automatron_camera_panel ~= nil)
    assert.is_true(button.toggled)
    camera.gui_click(state(), {button = defines.mouse_button_type.left, element = button, player_index = 1})
    assert.is_nil(player.gui.left.automatron_camera_panel)
    assert.is_false(button.toggled)
    camera.player_left(state(), {player_index = 1})
    assert.is_nil(mod_gui.get_button_flow(player).automatron_camera)
    reset()
  end)

  test("player leaving keeps consent, removal revokes it", function()
    local frame = open_panel()
    click(frame.automatron_camera_remote, 1)
    camera.player_left(state(), {player_index = 1})
    assert.is_nil(game.get_player(1).gui.left.automatron_camera_panel)
    assert.are.equal(state().camera.owner_index, 1)
    camera.player_removed(state(), {player_index = 1})
    assert.is_nil(state().camera.owner_index)
    assert.is_nil(state().camera.players[1])
    reset()
  end)
end)
