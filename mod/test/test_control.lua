local helpers = require("test.helpers")
local invoke, dispatch = helpers.invoke, helpers.dispatch

describe("control (chengjiang 1.0.3)", function()
  test("execute_command reports an unknown command", function()
    local result = invoke("execute_command", {name = "no-such-command"})
    assert.is_false(result.ok)
    assert.is_string(result.error)
  end)

  test("set_game_speed clamps to 1000", function()
    local previous = game.speed
    local result = invoke("set_game_speed", {speed = 2000})
    assert.are.equal(result.speed, 1000)
    assert.are.equal(game.speed, 1000)
    invoke("set_game_speed", {speed = previous})
  end)

  test("set_tick_paused toggles the tick", function()
    local result = invoke("set_tick_paused", {tick_paused = true})
    assert.is_true(result.tick_paused)
    assert.is_true(game.tick_paused)
    invoke("set_tick_paused", {tick_paused = false})
  end)

  test("save_game reports ok", function()
    local result = invoke("save_game", {})
    assert.is_true(result.ok)
  end)
end)
