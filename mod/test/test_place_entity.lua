local helpers = require("test.helpers")
local invoke, agent = helpers.invoke, helpers.agent

describe("place_entity", function()
  test("place_entity places a stone furnace within reach", function()
    local a = agent()
    local before = a.get_main_inventory().get_item_count{name = "stone-furnace"}
    a.get_main_inventory().insert{name = "stone-furnace", count = 1}
    local pos = {x = a.position.x + 2, y = a.position.y + 2}
    local result = invoke("place_entity", {item = "stone-furnace", position = pos})
    assert.are.equal(result.name, "stone-furnace")
    assert.is_true(math.abs(result.position.x - pos.x) < 1.5, "placed at wrong x")
    assert.is_true(math.abs(result.position.y - pos.y) < 1.5, "placed at wrong y")
    -- placing consumes exactly one item; earlier tests may leave others
    assert.are.equal(a.get_main_inventory().get_item_count{name = "stone-furnace"}, before)
    local entity = a.surface.find_entity("stone-furnace", result.position)
    assert.is_truthy(entity)
    assert.are.equal(entity.unit_number, result.unit_number)
  end)
end)
