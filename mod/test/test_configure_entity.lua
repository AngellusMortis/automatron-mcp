local helpers = require("test.helpers")
local invoke, agent = helpers.invoke, helpers.agent

describe("configure_entity", function()
  test("configure_entity rotates an entity", function()
    local a = agent()
    -- belts have next_direction, so rotate() actually changes direction;
    -- furnaces do not, and direction is read-only without it.
    a.get_main_inventory().insert{name = "transport-belt", count = 1}
    local placed = invoke("place_entity", {item = "transport-belt",
      position = {x = a.position.x + 6, y = a.position.y - 4}})
    local belt = a.surface.find_entity("transport-belt", placed.position)
    assert.is_truthy(belt)
    local before = belt.direction
    local result = invoke("configure_entity", {unit_number = belt.unit_number, rotate = true})
    assert.are.equal(result.name, "transport-belt")
    assert.is_true(belt.direction ~= before, "direction did not change")
  end)
end)
