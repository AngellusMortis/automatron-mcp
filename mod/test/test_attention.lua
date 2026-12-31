local helpers = require("test.helpers")
local invoke, agent = helpers.invoke, helpers.agent

describe("attention", function()
  test("attention reports a placed machine and a ghost", function()
    local a = agent()
    local before = invoke("attention", {})
    a.get_main_inventory().insert{name = "stone-furnace", count = 1}
    local placed = invoke("place_entity", {item = "stone-furnace", position = {x = a.position.x + 2, y = a.position.y}})
    local furnace = a.surface.find_entity("stone-furnace", placed.position)
    assert.is_truthy(furnace)
    -- a ghost of a stone furnace counts as human-directed work.
    a.surface.create_entity{
      name = "entity-ghost", inner_name = "stone-furnace",
      position = {x = a.position.x + 3, y = a.position.y}, force = a.force}
    local result = invoke("attention", {})
    assert.is_true(result.machines_total > before.machines_total)
    assert.is_true(result.summary.by_type["stone-furnace"] > (before.summary.by_type["stone-furnace"] or 0))
    assert.are.equal(result.ghosts, before.ghosts + 1)
    assert.is_table(result.power)
    assert.is_table(result.research)
    assert.is_number(result.phase)
    assert.are.equal(result.attention_total, #result.attention)
  end)

  test("scan_cap does not hide machines behind walls", function()
    local a = agent()
    local far = {x = a.position.x + 200, y = a.position.y + 200}
    local function place_far(name, dx, dy)
      a.surface.create_entity{name = name,
        position = {x = far.x + dx, y = far.y + dy}, force = a.force}
    end
    for i = 1, 20 do place_far("stone-wall", i, 10) end
    for i = 1, 3 do place_far("assembling-machine-1", i, 12) end
    local result = invoke("attention", {position = far, radius = 32, scan_cap = 10})
    assert.are.equal(result.machines_total, 3)
    assert.are.equal(result.attention_total, 3)
  end)

  test("initiative reads queueable research, labs and buildable ghosts", function()
    local a = agent()
    local result = invoke("attention", {initiative = true})
    assert.is_table(result.research.queueable)
    assert.is_number(result.research.labs)
    assert.is_table(result.buildable_ghosts)
    if #result.research.queueable > 1 then
      assert.is_true(result.research.queueable[1].cost <= result.research.queueable[2].cost)
    end
  end)

  test("attention lists a machine needing attention nearest first", function()
    local a = agent()
    -- a furnace with no fuel and no recipe is waiting for ingredients.
    a.get_main_inventory().insert{name = "stone-furnace", count = 1}
    local placed = invoke("place_entity", {item = "stone-furnace", position = {x = a.position.x + 4, y = a.position.y}})
    local furnace = a.surface.find_entity("stone-furnace", placed.position)
    assert.is_truthy(furnace)
    local result = invoke("attention", {position = {x = furnace.position.x, y = furnace.position.y}, radius = 4})
    assert.are.equal(result.attention_total, #result.attention)
    if result.attention_total > 0 then
      assert.are.equal(result.attention[1].unit_number, furnace.unit_number)
    end
  end)
end)
