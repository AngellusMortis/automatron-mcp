local helpers = require("test.helpers")
local invoke, agent, until_true = helpers.invoke, helpers.agent, helpers.until_true

describe("craft", function()
  test("craft queues a recipe and completes", function()
    local a = agent()
    a.get_main_inventory().insert{name = "iron-plate", count = 2}
    local started = invoke("craft", {recipe = "iron-gear-wheel", count = 1, timeout = 120})
    assert.are.equal(started.queued, 1)
    until_true(function()
      return invoke("action_status", {action_id = started.action_id}).status == "succeeded"
    end, 60 * 60, function()
      assert.is_true(a.get_main_inventory().get_item_count{name = "iron-gear-wheel"} >= 1)
    end)
  end)
end)
