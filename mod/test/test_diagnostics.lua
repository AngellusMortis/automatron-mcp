local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("diagnostics", function()
  test("inspect_power returns networks and starved", function()
    local result = invoke("inspect_power", {})
    assert.is_table(result.networks)
    assert.is_table(result.starved)
    assert.is_number(result.tick)
  end)

  test("inspect_power attributes starved and accumulators per network", function()
    local helpers = require("test.helpers")
    local a = helpers.agent()
    local surface = a.surface
    local pole1 = surface.create_entity{
      name = "medium-electric-pole", position = {x = a.position.x + 10, y = a.position.y},
      force = a.force}
    local pole2 = surface.create_entity{
      name = "medium-electric-pole", position = {x = a.position.x - 10, y = a.position.y},
      force = a.force}
    -- far enough apart that the two poles are separate networks
    local machine = surface.create_entity{
      name = "assembling-machine-1", position = {x = a.position.x + 11, y = a.position.y},
      force = a.force}
    local acc = surface.create_entity{
      name = "accumulator", position = {x = a.position.x - 11, y = a.position.y},
      force = a.force}
    local result = invoke("inspect_power", {})
    local by_id = {}
    for _, net in ipairs(result.networks) do by_id[net.id] = net end
    local net1, net2 = by_id[pole1.electric_network_id], by_id[pole2.electric_network_id]
    assert.is_truthy(net1)
    assert.is_truthy(net2)
    assert.are_not.equal(net1.id, net2.id)
    assert.are.equal(net1.accumulator_count, 0)
    assert.are.equal(net2.accumulator_count, 1)
    assert.is_number(net2.accumulator_charge)
    assert.is_true(net1.starved.no_power + net1.starved.low_power >= 1)
    assert.are.equal(net2.starved.no_power, 0)
    assert.are.equal(net2.starved.low_power, 0)
    local starved_names = {}
    for _, entry in ipairs(result.starved) do starved_names[entry.name] = true end
    assert.is_true(starved_names[machine.name])
    assert.is_false(starved_names["accumulator"])
    assert.is_false(starved_names["medium-electric-pole"])
    surface.destroy()
  end)

  test("inspect_threats returns counts and nearest", function()
    local result = invoke("inspect_threats", {})
    assert.is_table(result.counts)
    assert.is_table(result.nearest)
  end)

  test("inspect_pollution returns chunks and polluters", function()
    local result = invoke("inspect_pollution", {})
    assert.is_table(result.chunks)
    assert.is_table(result.polluters)
  end)

  test("inspect_pollution only reports chunks inside the radius", function()
    local helpers = require("test.helpers")
    local a = helpers.agent()
    local result = invoke("inspect_pollution", {position = {x = a.position.x, y = a.position.y}, radius = 32})
    for _, entry in ipairs(result.chunks) do
      assert.is_true(entry.chunk.x * 32 + 16 >= a.position.x - 64
        and entry.chunk.x * 32 + 16 <= a.position.x + 64
        and entry.chunk.y * 32 + 16 >= a.position.y - 64
        and entry.chunk.y * 32 + 16 <= a.position.y + 64)
    end
  end)

  test("inspect_defenses returns defenses", function()
    local result = invoke("inspect_defenses", {})
    assert.is_table(result.defenses)
    assert.is_table(result.counts)
  end)

  test("logistic_networks returns networks", function()
    local result = invoke("logistic_networks", {})
    assert.is_table(result.networks)
  end)

  test("logistic_networks finds an item outside the top list", function()
    local helpers = require("test.helpers")
    local a = helpers.agent()
    local surface = a.surface
    local port = surface.create_entity{name = "roboport",
      position = {x = a.position.x + 60, y = a.position.y}, force = a.force}
    local chest = surface.create_entity{name = "storage-chest",
      position = {x = a.position.x + 61, y = a.position.y}, force = a.force}
    local inv = chest.get_inventory(defines.inventory.chest)
    inv.insert{name = "iron-plate", count = 100}
    local result = invoke("logistic_networks", {item = "iron-plate", limit = 1})
    assert.is_true(#result.networks > 0)
    assert.are.equal(#result.networks[1].top_contents, 1)
    assert.is_true(#result.item_across > 0)
    assert.is_true(result.item_across[1].count >= 100)
  end)

  test("inspect_defenses ranks beyond the first 500 defenses", function()
    local helpers = require("test.helpers")
    local a = helpers.agent()
    local surface = a.surface
    local center = {x = a.position.x + 100, y = a.position.y}
    for i = 1, 501 do
      surface.create_entity{name = "stone-wall",
        position = {x = center.x + (i % 32), y = center.y + math.floor(i / 32)}, force = a.force}
    end
    surface.create_entity{name = "gun-turret", position = {x = center.x + 40, y = center.y},
      force = a.force}
    local result = invoke("inspect_defenses", {position = center, radius = 64, limit = 100})
    local seen = {}
    for _, entry in ipairs(result.defenses) do seen[entry.name] = (seen[entry.name] or 0) + 1 end
    assert.is_true((seen["gun-turret"] or 0) >= 1)
    assert.is_true((seen["stone-wall"] or 0) >= 501)
  end)

  test("inspect_transport returns stuck inserters", function()
    local result = invoke("inspect_transport", {})
    assert.is_table(result.stuck)
    assert.is_table(result.belts)
  end)

  test("inspect_resources returns patches", function()
    local result = invoke("inspect_resources", {})
    assert.is_table(result.patches)
  end)

  test("list_trains returns trains", function()
    local result = invoke("list_trains", {})
    assert.is_table(result.trains)
  end)

  test("inspect_area returns problems and power", function()
    local result = invoke("inspect_area", {})
    assert.is_table(result.problems)
    assert.is_table(result.power)
  end)

  test("aliases return the same shape", function()
    assert.is_table(invoke("base_power_overview", {}).networks)
    assert.is_table(invoke("base_defenses_overview", {}).defenses)
    assert.is_table(invoke("base_resources_overview", {}).patches)
  end)
end)
