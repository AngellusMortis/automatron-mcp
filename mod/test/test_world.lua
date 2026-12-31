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

  test("observe leaves entity_refs nil", function()
    local a = agent()
    a.get_main_inventory().insert{name = "wooden-chest", count = 1}
    local placed = invoke("place_entity", {item = "wooden-chest",
      position = {x = a.position.x + 6, y = a.position.y + 6}})
    invoke("observe", {position = placed.position, radius = 2})
    assert.is_nil(storage.automatron_mcp.entity_refs)
    local chest = a.surface.find_entity("wooden-chest", placed.position)
    if chest then chest.destroy() end
  end)

  test("observe records omit surface, normal quality and direction 0", function()
    local a = agent()
    local surface = a.surface
    local chest = surface.create_entity{name = "wooden-chest",
      position = {x = a.position.x + 30, y = a.position.y + 30}, force = a.force}
    local result = invoke("observe", {position = chest.position, radius = 2})
    assert.are.equal(result.surface, surface.name)
    local entry = nil
    for _, candidate in ipairs(result.entities) do
      if candidate.unit_number == chest.unit_number then entry = candidate end
    end
    assert.is_truthy(entry)
    assert.is_nil(entry.surface)
    assert.is_nil(entry.quality)
    assert.is_nil(entry.direction)
    local inspected = invoke("inspect_entity", {unit_number = chest.unit_number})
    assert.are.equal(inspected.surface, surface.name)
    assert.are.equal(inspected.quality, "normal")
    assert.are.equal(inspected.direction, 0)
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

  test("observe orders by y, then x, then unit_number", function()
    local a = agent()
    local surface = a.surface
    local base = {x = a.position.x + 12, y = a.position.y}
    local function wall(dx, dy)
      return surface.create_entity{name = "stone-wall",
        position = {x = base.x + dx, y = base.y + dy}, force = a.force}
    end
    wall(1, 0)
    wall(-1, 0)
    wall(0, -1)
    wall(0, 1)
    -- two robots on one position: unit_number decides their order.
    local robot1 = surface.create_entity{name = "construction-robot",
      position = {x = base.x + 2, y = base.y + 2}, force = a.force}
    local robot2 = surface.create_entity{name = "construction-robot",
      position = {x = base.x + 2, y = base.y + 2}, force = a.force}
    local result = invoke("observe", {position = base, radius = 4, types = {"wall", "construction-robot"}})
    assert.are.equal(result.total, 6)
    local previous = nil
    for _, entry in ipairs(result.entities) do
      if previous then
        assert.is_true(previous.position.y < entry.position.y
          or (previous.position.y == entry.position.y and previous.position.x < entry.position.x)
          or (previous.position.y == entry.position.y and previous.position.x == entry.position.x
            and previous.unit_number < entry.unit_number),
          "entities are not ordered by y, x, unit_number")
      end
      previous = entry
    end
    local first, second = result.entities[5], result.entities[6]
    assert.are.equal(first.unit_number, math.min(robot1.unit_number, robot2.unit_number))
    assert.are.equal(second.unit_number, math.max(robot1.unit_number, robot2.unit_number))
    -- pages do not overlap and cover the whole result.
    local page1 = invoke("observe", {position = base, radius = 4,
      types = {"wall", "construction-robot"}, limit = 4})
    local page2 = invoke("observe", {position = base, radius = 4,
      types = {"wall", "construction-robot"}, limit = 4, offset = 4})
    assert.are.equal(#page1.entities, 4)
    assert.are.equal(#page2.entities, 2)
    assert.are.equal(page2.next_offset, nil)
    for _, entry in ipairs(page1.entities) do
      for _, other in ipairs(page2.entities) do
        assert.is_false(entry.unit_number == other.unit_number)
      end
    end
  end)

  test("observe marked_for_deconstruction returns only marked entities", function()
    local a = agent()
    local surface = a.surface
    local base = {x = a.position.x + 20, y = a.position.y}
    local tree = surface.create_entity{name = "tree-01",
      position = {x = base.x, y = base.y}, force = a.force}
    local chest = surface.create_entity{name = "wooden-chest",
      position = {x = base.x + 1, y = base.y}, force = a.force}
    surface.create_entity{name = "stone-wall",
      position = {x = base.x + 2, y = base.y}, force = a.force}
    tree.order_deconstruction(a.force)
    chest.order_deconstruction(a.force)
    local result = invoke("observe", {position = base, radius = 3,
      statuses = {"marked_for_deconstruction"}})
    assert.are.equal(result.total, 2)
    local names = {}
    for _, entry in ipairs(result.entities) do names[entry.name] = true end
    assert.is_true(names["tree-01"])
    assert.is_true(names["wooden-chest"])
    assert.is_nil(names["stone-wall"])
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

  test("inspect_entity detailed records keep recipe, inventories and rail_connections", function()
    local a = agent()
    local surface = a.surface
    local chest = surface.create_entity{name = "wooden-chest",
      position = {x = a.position.x - 2, y = a.position.y + 2}, force = a.force}
    chest.get_inventory(defines.inventory.chest).insert{name = "iron-plate", count = 3}
    local chest_result = invoke("inspect_entity", {unit_number = chest.unit_number})
    assert.is_table(chest_result.inventories)
    assert.is_true(#chest_result.inventories >= 1)
    for _, inv in ipairs(chest_result.inventories) do
      assert.is_nil(inv.aliases)
      assert.is_true(inv.slots > 0)
    end
    local named_chest = false
    for _, inv in ipairs(chest_result.inventories) do
      if inv.name == "chest" then named_chest = true end
    end
    assert.is_true(named_chest, "detailed chest inventory is not named by role")
    local found = false
    for _, inv in ipairs(chest_result.inventories) do
      for _, entry in ipairs(inv.contents) do
        if entry.name == "iron-plate" then found = true end
      end
    end
    assert.is_true(found, "chest inventory missing iron-plate")
    local machine = surface.create_entity{name = "assembling-machine-1",
      position = {x = a.position.x + 6, y = a.position.y + 6}, force = a.force}
    machine.set_recipe("iron-gear-wheel")
    local machine_result = invoke("inspect_entity", {unit_number = machine.unit_number})
    assert.are.equal(machine_result.recipe, "iron-gear-wheel")
    local rail_a = surface.create_entity{name = "straight-rail", direction = defines.direction.east,
      position = {x = a.position.x + 10, y = a.position.y + 10}, force = a.force}
    local rail_b = surface.create_entity{name = "straight-rail", direction = defines.direction.east,
      position = {x = a.position.x + 12, y = a.position.y + 10}, force = a.force}
    local rail_result = invoke("inspect_entity", {unit_number = rail_a.unit_number})
    assert.is_table(rail_result.rail_connections)
    assert.is_true(#rail_result.rail_connections >= 1)
    local connected = false
    for _, conn in ipairs(rail_result.rail_connections) do
      if conn.unit_number == rail_b.unit_number then connected = true end
    end
    assert.is_true(connected, "rail_connections missing the connected rail")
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

  test("prototypes and recipes return the same result twice", function()
    local first = invoke("prototypes", {kind = "entity", query = "stone-furnace"})
    local second = invoke("prototypes", {kind = "entity", query = "stone-furnace"})
    assert.are.equal(first.total, second.total)
    assert.are.equal(#first.prototypes, #second.prototypes)
    local recipes_first = invoke("recipes", {query = "iron-gear-wheel"})
    local recipes_second = invoke("recipes", {query = "iron-gear-wheel"})
    assert.are.equal(recipes_first.total, recipes_second.total)
    assert.are.equal(recipes_first.recipes[1].name, recipes_second.recipes[1].name)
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
