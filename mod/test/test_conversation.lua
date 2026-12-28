local mod_gui = require("__core__/lualib/mod-gui")
local helpers = require("test.helpers")
local invoke, ask_command, until_true = helpers.invoke, helpers.ask, helpers.until_true
local conversation = require("lib.conversation")
local gui = require("lib.conversation_gui")

-- One player asks two agents; the queue must keep them apart.
local function ask(agent_name, text)
  return conversation.submit(storage.automatron_mcp, 1, agent_name, text)
end

describe("conversation (KillM 0.1.34)", function()
  test("poll returns only the asked agent's pending messages", function()
    assert.is_true(ask("zed", "what is the phase?"))
    -- Second ask would hit the 120-tick interval; wait it out, then ask again.
    local first_tick = game.tick
    until_true(function() return game.tick - first_tick >= 130 end, 140, function()
      assert.is_true(ask("zed", "and the next phase?"))
    end)
    local polled = invoke("conversation_poll", {agent = "zed"})
    assert.is_true(#polled.messages >= 1)
    for _, message in ipairs(polled.messages) do
      assert.are.equal(message.agent, "zed")
      assert.are.equal(message.player, game.get_player(1).name)
    end
    local other = invoke("conversation_poll", {agent = "other"})
    assert.are.equal(#other.messages, 0)
  end)

  test("conversation panel lists only the player's agents", function()
    local player = game.get_player(1)
    -- The registry the MCP pushes lists zed for this player and other for nobody.
    invoke("conversation_poll", {agent = "zed", registry = {
      zed = {player.name}, other = {"someone-else"}}})
    ask_command({player_index = 1, parameter = "gui"})
    local frame = player.gui.screen.automatron_conversation_frame
    assert.is_true(frame ~= nil and frame.valid)
    local picker = frame.automatron_conversation_row.automatron_conversation_agent
    assert.are.equal(#picker.items, 1)
    assert.are.equal(picker.items[1], "zed")
    local history = frame.automatron_conversation_history
    assert.is_true(history ~= nil and history.valid)
    gui.close(storage.automatron_mcp, 1)
    assert.is_nil(player.gui.screen.automatron_conversation_frame)
  end)

  test("toolbar button appears on join", function()
    -- on_player_joined_game already fired for player 1; the button must
    -- exist without a manual toolbar() call
    local player = game.get_player(1)
    local button = mod_gui.get_button_flow(player).automatron
    assert.is_true(button ~= nil and button.valid)
    gui.player_left(storage.automatron_mcp, {player_index = 1})
    assert.is_nil(mod_gui.get_button_flow(player).automatron)
  end)

  test("toolbar button toggles the panel", function()
    local player = game.get_player(1)
    gui.toolbar(storage.automatron_mcp, {player_index = 1})
    local button = mod_gui.get_button_flow(player).automatron
    assert.is_true(button ~= nil and button.valid)
    gui.toolbar(storage.automatron_mcp, {player_index = 1})
    assert.is_true(mod_gui.get_button_flow(player).automatron == button)
    gui.gui_click(storage.automatron_mcp, {element = button, player_index = 1})
    assert.is_true(player.gui.screen.automatron_conversation_frame ~= nil)
    assert.is_true(button.toggled)
    gui.gui_click(storage.automatron_mcp, {element = button, player_index = 1})
    assert.is_nil(player.gui.screen.automatron_conversation_frame)
    assert.is_false(button.toggled)
    gui.player_left(storage.automatron_mcp, {player_index = 1})
    assert.is_nil(mod_gui.get_button_flow(player).automatron)
  end)

  test("claim, reply and release move a message through its states", function()
    local polled = invoke("conversation_poll", {agent = "zed"})
    local id = polled.messages[1].id
    local claimed = invoke("conversation_claim", {id = id})
    assert.are.equal(claimed.agent, "zed")
    assert.is_string(claimed.text)
    assert.is_table(claimed.history)
    assert.is_table(claimed.context)
    local released = invoke("conversation_release", {id = id})
    assert.is_true(released.ok)
    local reclaimed = invoke("conversation_claim", {id = id})
    assert.are.equal(reclaimed.id, id)
    local replied = invoke("conversation_reply", {id = id, text = "phase 0"})
    assert.is_true(replied.ok)
  end)
end)
