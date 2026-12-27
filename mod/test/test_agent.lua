local helpers = require("test.helpers")
local invoke, get_agent, agent, until_true = helpers.invoke, helpers.get_agent, helpers.agent, helpers.until_true

describe("agent_status and respawn_agent", function()
  test("agent_status reports a live engineer with no running action", function()
    local status = invoke("agent_status", {})
    local a = agent()
    assert.are.equal(status.unit_number, a.unit_number)
    assert.are.equal(status.surface, a.surface.name)
    assert.are.equal(status.health, a.health)
    assert.are.same(status.position, a.position)
    assert.are.equal(status.action, nil)
    assert.are.equal(status.last_action, nil)
  end)

  test("respawn_agent is a no-op while the engineer is alive", function()
    local a = agent()
    local result = invoke("respawn_agent", {})
    assert.is_false(result.respawned)
    assert.are.equal(result.unit_number, a.unit_number)
    assert.are.equal(result.surface, a.surface.name)
  end)

  test("respawn_agent replaces a dead engineer", function()
    local old_unit = agent().unit_number
    agent().die()
    local result = invoke("respawn_agent", {})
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
