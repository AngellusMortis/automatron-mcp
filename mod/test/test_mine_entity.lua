local helpers = require("test.helpers")
local invoke, agent, until_true = helpers.invoke, helpers.agent, helpers.until_true

describe("mine_entity", function()
  test("mine_entity mines a stone entity into the inventory", function()
    local a = agent()
    a.get_main_inventory().insert{name = "stone-furnace", count = 1}
    local placed = invoke("place_entity", {item = "stone-furnace", position = {x = a.position.x + 2, y = a.position.y}})
    local furnace = a.surface.find_entity("stone-furnace", placed.position)
    assert.is_truthy(furnace)
    local before = a.get_main_inventory().get_item_count{name = "stone-furnace"}
    local started = invoke("mine_entity", {unit_number = furnace.unit_number, timeout = 120})
    assert.are.equal(started.status, "running")
    until_true(function()
      return invoke("action_status", {action_id = started.action_id}).status == "succeeded"
    end, 60 * 60, function()
      local after = a.get_main_inventory().get_item_count{name = "stone-furnace"}
      assert.is_true(after > before, "mining did not increase stone-furnace count")
    end)
  end)

  test("deconstruct_entity marks and mines the entity", function()
    local a = agent()
    a.get_main_inventory().insert{name = "stone-furnace", count = 1}
    local placed = invoke("place_entity", {item = "stone-furnace", position = {x = a.position.x + 2, y = a.position.y}})
    local furnace = a.surface.find_entity("stone-furnace", placed.position)
    assert.is_truthy(furnace)
    local before = a.get_main_inventory().get_item_count{name = "stone-furnace"}
    local started = invoke("deconstruct_entity", {unit_number = furnace.unit_number, timeout = 120})
    assert.are.equal(started.status, "running")
    assert.is_true(started.marked_for_deconstruction)
    until_true(function()
      return invoke("action_status", {action_id = started.action_id}).status == "succeeded"
    end, 60 * 60, function()
      local after = a.get_main_inventory().get_item_count{name = "stone-furnace"}
      assert.is_true(after > before, "mining did not increase stone-furnace count")
    end)
  end)
end)
