local helpers = require("test.helpers")
local invoke, agent, dispatch = helpers.invoke, helpers.agent, helpers.dispatch

-- LuaEntity.color comes back as 0-1 float32 (the engine stores uint8),
-- while the stored nameplate and the operation params use 0-255.
local function assert_color_255(actual, r, g, b)
  assert.are.equal(actual.a, 1)
  assert.are.near(actual.r, r / 255, 0.001)
  assert.are.near(actual.g, g / 255, 0.001)
  assert.are.near(actual.b, b / 255, 0.001)
end

describe("nameplate", function()
  test("engineer spawns named Automatron in dark gray", function()
    local a = agent()
    assert.are.equal(a.name_tag, "Automatron")
    assert_color_255(a.color, 38, 38, 38)
  end)

  test("rename_player sets the name tag", function()
    local result = invoke("rename_player", {name = "Bender"})
    assert.are.equal(result.name, "Bender")
    assert.are.equal(agent().name_tag, "Bender")
    local status = invoke("player_status", {})
    assert.are.equal(status.name_tag, "Bender")
  end)

  test("set_player_color sets the color", function()
    local result = invoke("set_player_color", {r = 255, g = 128, b = 0})
    assert.are.same(result.color, {r = 255, g = 128, b = 0})
    assert_color_255(agent().color, 255, 128, 0)
    local status = invoke("player_status", {})
    assert_color_255(status.color, 255, 128, 0)
  end)

  test("nameplate survives respawn", function()
    invoke("rename_player", {name = "WALL·E"})
    invoke("set_player_color", {r = 230, g = 230, b = 230})
    agent().die()
    invoke("respawn_player", {})
    assert.are.equal(agent().name_tag, "WALL·E")
    assert_color_255(agent().color, 230, 230, 230)
  end)

  test("/automatron name renames the engineer", function()
    local player = game.connected_players[1]
    dispatch({player_index = player.index, parameter = "name Bender Bending Rodriguez"})
    assert.are.equal(agent().name_tag, "Bender Bending Rodriguez")
  end)

  test("a chart tag follows the engineer on the map", function()
    invoke("rename_player", {name = "Taggy"})
    local pos = agent().position
    local area = {{pos.x - 1, pos.y - 1}, {pos.x + 1, pos.y + 1}}
    local tags = game.forces.player.find_chart_tags(agent().surface, area)
    -- exactly one: a stale tag would leave a second, outdated marker
    assert.are.equal(#tags, 1)
    local tag = tags[1]
    assert.are.equal(tag.text, agent().name_tag)
    assert.are.same(tag.position, pos)
    assert.are.equal(tag.icon.name, "signal-dot")
  end)

  test("/automatron color sets the engineer color", function()
    local player = game.connected_players[1]
    dispatch({player_index = player.index, parameter = "color 51 102 153"})
    assert_color_255(agent().color, 51, 102, 153)
  end)
end)
