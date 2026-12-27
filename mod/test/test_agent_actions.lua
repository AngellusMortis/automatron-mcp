local helpers = require("test.helpers")
local invoke, agent, until_true = helpers.invoke, helpers.agent, helpers.until_true

describe("preflight_action and shoot_at", function()
  test("preflight_action approves a reachable, stocked placement", function()
    local a = agent()
    a.get_main_inventory().insert{name = "stone-furnace", count = 1}
    local result = invoke("preflight_action", {kind = "place", item = "stone-furnace",
      position = {x = a.position.x - 4, y = a.position.y}})
    assert.is_true(result.can_now)
    assert.are.equal(result.reason, "ok")
    assert.is_true(result.checks.stock)
    assert.is_true(result.checks.placement)
  end)

  test("preflight_action rejects a placement with no stock", function()
    local a = agent()
    local result = invoke("preflight_action", {kind = "place", item = "steel-furnace",
      position = {x = a.position.x, y = a.position.y + 4}})
    assert.is_false(result.can_now)
    assert.are.equal(result.reason, "missing_item")
  end)

  test("shoot_at completes and succeeds", function()
    local a = agent()
    local started = invoke("shoot_at", {position = {x = a.position.x + 4, y = a.position.y},
      seconds = 2})
    assert.are.equal(started.status, "running")
    until_true(function()
      return invoke("action_status", {action_id = started.action_id}).status == "succeeded"
    end, 60 * 30)
  end)
end)
