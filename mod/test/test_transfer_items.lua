local helpers = require("test.helpers")
local invoke, agent = helpers.invoke, helpers.agent

describe("transfer_items and entity_inventory", function()
  test("transfer_items moves items to and from an entity", function()
    local a = agent()
    -- transfer_items resolves unit_number via entity_refs, populated
    -- only by place_entity; place a chest first.
    a.get_main_inventory().insert{name = "wooden-chest", count = 1}
    local placed = invoke("place_entity", {item = "wooden-chest",
      position = {x = a.position.x + 4, y = a.position.y + 4}})
    local chest = a.surface.find_entity("wooden-chest", placed.position)
    assert.is_truthy(chest)
    a.get_main_inventory().insert{name = "iron-plate", count = 5}
    local to = invoke("transfer_items", {unit_number = chest.unit_number, direction = "to_entity",
      item = "iron-plate", count = 3})
    assert.are.equal(to.transferred, 3)
    assert.are.equal(to.source_count, 2)
    assert.are.equal(to.destination_count, 3)
    local inventory = invoke("entity_inventory", {unit_number = chest.unit_number})
    -- get_contents() returns a list of {name, count} stacks, not a map
    local found
    for _, stack in ipairs(inventory.contents) do
      if stack.name == "iron-plate" then found = stack.count end
    end
    assert.are.equal(found, 3)
    local from = invoke("transfer_items", {unit_number = chest.unit_number, direction = "from_entity",
      item = "iron-plate", count = 2})
    assert.are.equal(from.transferred, 2)
    assert.are.equal(from.destination_count, 4)
  end)

  test("entity_inventory reports free slots before the bar only", function()
    -- count_empty_stacks ignores bar limits, so free_slots must count
    -- only the empty stacks before the bar (KillM 0.1.14 by claudio_sbc).
    -- a chest has no bar, so free_slots equals empty_slots and bar is
    -- one past the last slot.
    local a = agent()
    a.get_main_inventory().insert{name = "wooden-chest", count = 1}
    local placed = invoke("place_entity", {item = "wooden-chest",
      position = {x = a.position.x + 6, y = a.position.y + 6}})
    local chest = a.surface.find_entity("wooden-chest", placed.position)
    assert.is_truthy(chest)
    local inv = chest.get_inventory(defines.inventory.chest)
    inv.insert{name = "iron-plate", count = 3}
    local result = invoke("entity_inventory", {unit_number = chest.unit_number})
    assert.are.equal(result.bar, result.slots + 1)
    assert.are.equal(result.free_slots, result.empty_slots)
    assert.are.equal(result.free_slots, result.slots - 1)
  end)
end)
