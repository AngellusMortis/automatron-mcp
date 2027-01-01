local helpers = require("test.helpers")
local invoke, get_agent, agent, until_true = helpers.invoke, helpers.get_agent, helpers.agent, helpers.until_true

describe("player_status and respawn_player", function()
  test("player_status reports a live engineer with no running action", function()
    local status = invoke("player_status", {})
    local a = agent()
    assert.are.equal(status.unit_number, a.unit_number)
    assert.are.equal(status.surface, a.surface.name)
    assert.are.equal(status.health, a.health)
    assert.are.same(status.position, a.position)
    assert.are.equal(status.action, nil)
    assert.are.equal(status.last_action, nil)
  end)

  test("player_status reports armor, equipment, guns, ammo and alerts without error", function()
    local status = invoke("player_status", {})
    assert.is_table(status.alerts)
    assert.is_table(status.armor)
    assert.are.equal(#status.armor, 0)
    assert.are.equal(status.equipment, nil)
  end)

  test("player_status reports research-modifiable attributes", function()
    local status = invoke("player_status", {})
    assert.is_table(status.attributes)
    assert.is_number(status.attributes.crafting_speed_modifier)
    assert.is_number(status.attributes.mining_speed_modifier)
    assert.is_number(status.attributes.running_speed_modifier)
    assert.is_number(status.attributes.crafting_speed)
    assert.is_number(status.attributes.health_bonus)
    assert.is_number(status.attributes.reach_distance_bonus)
  end)

  test("the engineer clears fog of war around itself", function()
    local a = agent()
    -- clear_chart and chart are requests the engine applies over ticks
    a.force.clear_chart(a.surface)
    local chunk = {x = math.floor(a.position.x / 32), y = math.floor(a.position.y / 32)}
    until_true(function()
      return not a.force.is_chunk_charted(a.surface, chunk)
    end, 60, function()
      invoke("respawn_player", {})
      local b = agent()
      local home = {x = math.floor(b.position.x / 32), y = math.floor(b.position.y / 32)}
      until_true(function() return b.force.is_chunk_charted(b.surface, home) end, 60)
    end)
  end)

  test("fog of war clears the whole chunks the human disc touches", function()
    -- a human charts a 64-tile disc (two chunks in every direction);
    -- the engineer must chart the same disc, so a chunk just inside it
    -- charts and one just outside it does not
    local a = agent()
    local radius = 64
    a.force.clear_chart(a.surface)
    local inside = {x = math.floor((a.position.x + radius - 1) / 32), y = math.floor(a.position.y / 32)}
    local outside = {x = math.floor((a.position.x + radius + 33) / 32), y = math.floor(a.position.y / 32)}
    until_true(function()
      return not a.force.is_chunk_charted(a.surface, inside)
    end, 60, function()
      invoke("respawn_player", {})
      local b = agent()
      local inside = {x = math.floor((b.position.x + radius - 1) / 32), y = math.floor(b.position.y / 32)}
      local outside = {x = math.floor((b.position.x + radius + 33) / 32), y = math.floor(b.position.y / 32)}
      until_true(function() return b.force.is_chunk_charted(b.surface, inside) end, 60)
      -- a chunk beyond the snapped disc must stay uncharted once the disc is charted
      until_true(function() return b.force.is_chunk_charted(b.surface, inside) end, 60)
      assert.is_false(b.force.is_chunk_charted(b.surface, outside))
    end)
  end)

  test("respawn_player is a no-op while the engineer is alive", function()
    local a = agent()
    local result = invoke("respawn_player", {})
    assert.is_false(result.respawned)
    assert.are.equal(result.unit_number, a.unit_number)
    assert.are.equal(result.surface, a.surface.name)
  end)

  test("respawn_player replaces a dead engineer", function()
    local old_unit = agent().unit_number
    agent().die()
    local result = invoke("respawn_player", {})
    assert.is_true(result.respawned)
    assert.is_true(result.unit_number ~= old_unit)
    assert.are.equal(agent().unit_number, result.unit_number)
  end)

  test("a dead engineer respawns on its own", function()
    local old_unit = agent().unit_number
    agent().die()
    until_true(function()
      local current = get_agent()
      return current ~= nil and current.unit_number ~= old_unit
    end, 60 * 30, function()
      assert.is_true(agent().unit_number ~= old_unit)
    end)
  end)
end)
