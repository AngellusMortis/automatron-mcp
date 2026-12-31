local helpers = require("test.helpers")
local invoke, agent = helpers.invoke, helpers.agent

describe("metrics", function()
  test("server_status reports tick, players and mods", function()
    local result = invoke("server_status", {})
    assert.is_number(result.tick)
    assert.are.equal(result.tick_paused, game.tick_paused)
    assert.are.equal(result.connected_players, #game.connected_players)
    assert.is_string(result.factorio_version)
    assert.are.equal(result.factorio_version, script.active_mods.base)
    assert.is_table(result.active_mods)
    assert.is_number(result.speed)
  end)

  test("performance_metrics reports speed and pause state", function()
    local result = invoke("performance_metrics", {})
    assert.are.equal(result.game_speed, game.speed)
    assert.are.equal(result.tick_paused, game.tick_paused)
    assert.is_number(result.tick)
  end)

  test("memory_metrics reports surfaces and forces", function()
    local result = invoke("memory_metrics", {})
    assert.is_table(result.surfaces)
    assert.is_table(result.forces)
    assert.is_number(result.connected_players)
  end)

  test("memory_metrics reports loaded_chunks per surface", function()
    local result = invoke("memory_metrics", {})
    assert.is_true(#result.surfaces > 0)
    for _, entry in ipairs(result.surfaces) do
      assert.is_number(entry.loaded_chunks)
      assert.is_true(entry.loaded_chunks > 0)
    end
  end)

  test("entity_metrics reports a census per surface", function()
    local result = invoke("entity_metrics", {})
    assert.is_table(result.surfaces)
    assert.is_true(#result.surfaces > 0)
    assert.is_number(result.surfaces[1].total)
  end)

  test("entity_metrics counts by type and by force", function()
    local a = agent()
    local surface = a.surface
    for i = 1, 3 do
      surface.create_entity{name = "stone-wall",
        position = {x = a.position.x + 20, y = a.position.y + i}, force = a.force}
    end
    for i = 1, 2 do
      surface.create_entity{name = "assembling-machine-1",
        position = {x = a.position.x + 22, y = a.position.y + i}, force = a.force}
    end
    local result = invoke("entity_metrics", {})
    local census = result.surfaces[1]
    local function entry(entries, name)
      for _, entry in ipairs(entries) do if entry.name == name then return entry end end
    end
    assert.is_truthy(entry(census.top_types, "stone-wall"))
    assert.is_true(entry(census.top_types, "stone-wall").count >= 3)
    assert.is_truthy(entry(census.top_types, "assembling-machine-1"))
    assert.is_true(entry(census.top_types, "assembling-machine-1").count >= 2)
    assert.is_truthy(entry(census.top_forces, a.force.name))
    assert.is_true(entry(census.top_forces, a.force.name).count >= 5)
  end)

  test("entity_metrics ranks types beyond the first 500 entities", function()
    local a = agent()
    local surface = a.surface
    for i = 1, 501 do
      surface.create_entity{name = "transport-belt",
        position = {x = a.position.x + 30 + (i % 10), y = a.position.y + math.floor(i / 10)},
        force = a.force, direction = defines.direction.east}
    end
    for i = 1, 3 do
      surface.create_entity{name = "stone-wall",
        position = {x = a.position.x + 40, y = a.position.y + i}, force = a.force}
    end
    local result = invoke("entity_metrics", {})
    local census = result.surfaces[1]
    local seen = {}
    for _, entry in ipairs(census.top_types) do seen[entry.name] = entry.count end
    assert.is_true((seen["transport-belt"] or 0) >= 501)
    assert.is_true((seen["stone-wall"] or 0) >= 3)
  end)
end)
