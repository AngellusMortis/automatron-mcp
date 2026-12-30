local helpers = require("test.helpers")
local invoke, agent = helpers.invoke, helpers.agent

describe("world", function()
  test("world lists surfaces, players and forces", function()
    local result = invoke("world", {})
    assert.is_table(result.surfaces)
    assert.is_table(result.players)
    assert.is_table(result.forces)
    assert.is_number(result.tick)
    local nauvis = nil
    for _, surface in ipairs(result.surfaces) do
      if surface.name == "nauvis" then nauvis = surface end
    end
    assert.is_truthy(nauvis, "nauvis surface missing from world")
    assert.is_truthy(nauvis.index ~= nil)
  end)

  test("observe finds entities near a position", function()
    local a = agent()
    a.get_main_inventory().insert{name = "wooden-chest", count = 1}
    local placed = invoke("place_entity", {item = "wooden-chest",
      position = {x = a.position.x - 4, y = a.position.y + 2}})
    local result = invoke("observe", {position = placed.position, radius = 2})
    assert.are.equal(result.surface, a.surface.name)
    assert.is_true(result.total >= 1)
    local found = false
    for _, entry in ipairs(result.entities) do
      if entry.unit_number == placed.unit_number then found = true end
    end
    assert.is_true(found, "placed chest missing from observe")
  end)

  test("observe filters by status", function()
    local a = agent()
    a.get_main_inventory().insert{name = "wooden-chest", count = 1}
    local placed = invoke("place_entity", {item = "wooden-chest",
      position = {x = a.position.x + 4, y = a.position.y + 2}})
    local chest = a.surface.find_entity("wooden-chest", placed.position)
    assert.is_truthy(chest)
    chest.order_deconstruction(a.force)
    assert.is_true(chest.to_be_deconstructed())
    local matched = invoke("observe", {position = placed.position, radius = 2,
      statuses = {"marked_for_deconstruction"}})
    assert.is_true(matched.total >= 1)
    for _, entry in ipairs(matched.entities) do
      assert.is_true(entry.unit_number == placed.unit_number,
        "status filter returned an unmarked entity")
    end
    local other = invoke("observe", {position = placed.position, radius = 2,
      statuses = {"no_power"}})
    for _, entry in ipairs(other.entities) do
      assert.is_true(entry.unit_number ~= placed.unit_number, "status filter returned the marked chest")
    end
    assert.is_false(pcall(invoke, "observe",
      {position = placed.position, radius = 2, statuses = {"not_a_status"}}))
  end)

  test("inspect_entity returns detailed entity data", function()
    local a = agent()
    a.get_main_inventory().insert{name = "wooden-chest", count = 1}
    local placed = invoke("place_entity", {item = "wooden-chest",
      position = {x = a.position.x - 2, y = a.position.y + 2}})
    local result = invoke("inspect_entity", {unit_number = placed.unit_number})
    assert.are.equal(result.name, "wooden-chest")
    assert.are.equal(result.type, "container")
    assert.is_number(result.health)
    assert.is_table(result.inventories)
  end)

  test("inspect_flow reports transport support for a chest", function()
    local a = agent()
    a.get_main_inventory().insert{name = "wooden-chest", count = 1}
    local placed = invoke("place_entity", {item = "wooden-chest",
      position = {x = a.position.x + 4, y = a.position.y - 2}})
    local result = invoke("inspect_flow", {unit_number = placed.unit_number})
    assert.is_false(result.transport.supported)
    assert.is_table(result.fluids)
    assert.is_false(result.underground.supported)
    assert.are.equal(result.entity.name, "wooden-chest")
  end)

  test("prototypes lists entities matching a query", function()
    local result = invoke("prototypes", {kind = "entity", query = "stone-furnace"})
    assert.is_true(result.total >= 1)
    for _, entry in ipairs(result.prototypes) do
      assert.is_true(entry.name:find("stone-furnace", 1, true) ~= nil)
    end
  end)

  test("recipes lists enabled recipes", function()
    local result = invoke("recipes", {query = "iron-gear-wheel"})
    assert.are.equal(result.total, 1)
    assert.are.equal(result.recipes[1].name, "iron-gear-wheel")
    assert.is_true(result.recipes[1].enabled)
  end)

  test("research reports available technologies", function()
    local result = invoke("research", {})
    assert.is_table(result.available)
    assert.is_number(result.progress)
  end)

  test("production_stats reports zero flow for an untouched item", function()
    local result = invoke("production_stats", {item = "iron-plate"})
    assert.are.equal(result.item, "iron-plate")
    assert.are.equal(result.surface, agent().surface.name)
    assert.are.equal(result.produced, 0)
    assert.are.equal(result.consumed, 0)
    assert.is_number(result.tick)
  end)

  test("production_stats with a window reports deltas against the stored baseline", function()
    local first = invoke("production_stats", {item = "iron-plate", window = "5s"})
    assert.are.equal(first.window, "5s")
    assert.are.equal(first.window_ticks, 300)
    assert.are.equal(first.baseline_tick, nil)
    assert.are.equal(first.delta_produced, first.produced)
    local second = invoke("production_stats", {item = "iron-plate", window = "5s"})
    assert.is_number(second.baseline_tick)
    assert.are.equal(second.delta_produced, 0)
    assert.are.equal(second.deficit, false)
  end)

  test("trains lists no trains on an empty map", function()
    local result = invoke("trains", {})
    assert.is_table(result.trains)
    assert.are.equal(#result.trains, 0)
  end)
end)
