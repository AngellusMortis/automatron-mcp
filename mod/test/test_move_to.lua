local helpers = require("test.helpers")
local invoke, agent, until_true = helpers.invoke, helpers.agent, helpers.until_true

describe("move_to", function()
  test("move_to walks the engineer to the goal", function()
    local a = agent()
    local goal = {x = a.position.x + 10, y = a.position.y}
    local started = invoke("move_to", {x = goal.x, y = goal.y, within = 0.5, timeout = 120})
    assert.are.equal(started.status, "running")
    assert.is_string(started.action_id)
    until_true(function()
      return invoke("action_status", {action_id = started.action_id}).status == "succeeded"
    end, 60 * 120, function()
      assert.is_true(math.abs(agent().position.x - goal.x) <= 0.5)
    end)
  end)

  test("move_to rejects a second concurrent action", function()
    local first = invoke("move_to", {x = agent().position.x + 5, y = agent().position.y, timeout = 120})
    local ok = pcall(invoke, "move_to", {x = agent().position.x + 6, y = agent().position.y})
    assert.is_false(ok)
    invoke("cancel_action", {})
    until_true(function()
      return invoke("action_status", {action_id = first.action_id}).status == "cancelled"
    end, 60)
  end)
end)
