local helpers = require("test.helpers")
local invoke, dispatch, agent, get_agent, until_true =
  helpers.invoke, helpers.dispatch, helpers.agent, helpers.get_agent, helpers.until_true

-- Each describe toggles one setting and restores it in after_each, so a
-- failure leaves the mod back at defaults for the next file.
-- settings.global[name] is a ModSetting table; assigning .value on it is a
-- no-op, so replace the whole entry instead.
local function toggle(name, value)
  settings.global[name] = {value = value}
end

local function contains(list, name)
  for _, entry in ipairs(list) do
    if entry == name then return true end
  end
  return false
end

describe("scope settings", function()
  after_each(function()
    toggle("automatron-mcp-admin-enabled", true)
    toggle("automatron-mcp-player-enabled", true)
    toggle("automatron-mcp-write-enabled", true)
    toggle("automatron-mcp-conversation-enabled", true)
    toggle("automatron-mcp-chat-enabled", true)
  end)

  test("set_scope_enabled flips a setting from mod context", function()
    assert.is_true(invoke("set_scope_enabled", {scope = "admin", enabled = false}).ok)
    assert.is_false(invoke("admin_enabled", {}).enabled)
    assert.is_true(invoke("set_scope_enabled", {scope = "admin", enabled = true}).ok)
    assert.is_true(invoke("admin_enabled", {}).enabled)
    assert.is_false(invoke("set_scope_enabled", {scope = "nope", enabled = true}).ok)
  end)

  test("probes report the default state and read is always on", function()
    assert.is_true(invoke("admin_enabled", {}).enabled)
    assert.is_true(invoke("player_enabled", {}).enabled)
    assert.is_true(invoke("write_enabled", {}).enabled)
    assert.is_true(invoke("agent_enabled", {}).enabled)
    assert.is_true(invoke("chat_enabled", {}).enabled)
    local capabilities = invoke("help", {})
    for _, name in ipairs({"admin_enabled", "player_enabled", "write_enabled", "agent_enabled", "chat_enabled"}) do
      assert.is_truthy(contains(capabilities, name), "help is missing " .. name)
    end
  end)

  test("admin off makes control operations no-op", function()
    toggle("automatron-mcp-admin-enabled", false)
    assert.is_false(invoke("admin_enabled", {}).enabled)
    local result = invoke("execute_command", {name = "no-such-command"})
    assert.is_false(result.ok)
    assert.are.equal(result.error, "admin scope is disabled")
    local previous = game.speed
    local speed = invoke("set_game_speed", {speed = 2})
    assert.are.equal(speed.speed, previous)
    assert.are.equal(game.speed, previous)
    assert.are.equal(speed.error, "admin scope is disabled")
    local paused = invoke("set_tick_paused", {tick_paused = true})
    assert.is_false(paused.tick_paused)
    assert.is_false(game.tick_paused)
    assert.are.equal(paused.error, "admin scope is disabled")
  end)

  test("player off blocks player operations and the engineer respawn", function()
    toggle("automatron-mcp-player-enabled", false)
    assert.is_false(invoke("player_enabled", {}).enabled)
    assert.is_false(pcall(invoke, "rename_player", {name = "Nope"}))
    assert.is_false(pcall(invoke, "respawn_player", {}))
    local old_unit = agent().unit_number
    agent().die()
    -- Wait past the 300-tick respawn delay: no replacement may appear.
    local start_tick = game.tick
    until_true(function() return game.tick - start_tick >= 400 end, 450, function()
      local current = get_agent()
      assert.is_true(current == nil or current.unit_number == old_unit,
        "engineer respawned while player scope is off")
    end)
    -- after_each re-enables the scope; the respawn then completes.
    toggle("automatron-mcp-player-enabled", true)
    until_true(function()
      local current = get_agent()
      return current ~= nil and current.unit_number ~= old_unit
    end, 60 * 30)
  end)

  test("player off destroys the live engineer and re-enabling respawns it", function()
    local old_unit = agent().unit_number
    assert.is_true(storage.automatron_mcp.spawned)
    toggle("automatron-mcp-player-enabled", false)
    -- The destroy happens in agent.tick, so wait a tick for it to run.
    until_true(function() return get_agent() == nil end, 10, function()
      assert.is_false(storage.automatron_mcp.spawned)
    end)
    -- The corpse stays dead: a further wait must not bring it back.
    local start_tick = game.tick
    until_true(function() return game.tick - start_tick >= 5 end, 10)
    toggle("automatron-mcp-player-enabled", true)
    until_true(function()
      local current = get_agent()
      return current ~= nil and current.unit_number ~= old_unit
    end, 60 * 30)
  end)

  test("write off makes write operations no-op", function()
    toggle("automatron-mcp-write-enabled", false)
    assert.is_false(invoke("write_enabled", {}).enabled)
    assert.is_false(pcall(invoke, "research", {start = "automation-science-pack"}))
    assert.is_false(pcall(invoke, "blueprint_import", {data = "0eA"}))
    assert.is_false(invoke("save_game", {}).ok)
    assert.are.equal(#invoke("trains", {}).trains, 0)
  end)

  test("agent off disables the conversation queue and panel", function()
    toggle("automatron-mcp-conversation-enabled", false)
    assert.is_false(invoke("agent_enabled", {}).enabled)
    assert.are.equal(#invoke("conversation_poll", {agent = "zed"}).messages, 0)
    assert.is_false(pcall(invoke, "conversation_claim", {id = 1}))
    assert.is_false(pcall(invoke, "conversation_reply", {id = 1, text = "hi"}))
    dispatch({player_index = 1, parameter = "gui"})
    assert.is_nil(game.get_player(1).gui.screen.automatron_conversation_frame)
  end)
end)


describe("chat scope", function()
  test("agent requires chat", function()
    toggle("automatron-mcp-chat-enabled", false)
    assert.is_false(invoke("agent_enabled", {}).enabled)
    assert.is_false(invoke("chat_enabled", {}).enabled)
    toggle("automatron-mcp-chat-enabled", true)
    assert.is_true(invoke("agent_enabled", {}).enabled)
  end)
end)
