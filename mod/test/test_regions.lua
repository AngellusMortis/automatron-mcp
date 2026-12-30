local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("regions", function()
  test("register_region stores a region and world_overview lists it", function()
    local region = invoke("register_region", {name = "gears", area = {0, 0, 32, 32},
      targets = {["iron-gear-wheel"] = 60}})
    assert.are.equal(region.name, "gears")
    local overview = invoke("world_overview", {})
    local found = false
    for _, entry in ipairs(overview.regions) do
      if entry.name == "gears" then found = true end
    end
    assert.is_true(found)
  end)

  test("write_memory writes and read_memory reads a key", function()
    invoke("write_memory", {key = "note", value = "gears done"})
    local result = invoke("read_memory", {key = "note"})
    assert.are.equal(result.value, "gears done")
  end)

  test("region_scan counts entities in the area", function()
    invoke("register_region", {name = "scan-me", area = {0, 0, 16, 16}, targets = {}})
    local result = invoke("region_scan", {name = "scan-me"})
    assert.are.equal(result.name, "scan-me")
    assert.is_table(result.counts)
  end)

  test("trace_shortage returns clues for a recipe", function()
    invoke("register_region", {name = "shortage", area = {0, 0, 16, 16}, targets = {}})
    local result = invoke("trace_shortage", {region = "shortage", recipe = "iron-plate"})
    assert.are.equal(result.recipe, "iron-plate")
    assert.is_table(result.clues)
  end)

  test("production line compiles, simulates and validates", function()
    local line = invoke("compile_production_line", {recipe = "iron-gear-wheel", plan_id = 1})
    assert.is_number(line.id)
    local trial = invoke("simulate_line", {line_id = line.id, seconds = 60})
    assert.is_true(trial.ok)
    local ready = invoke("prepare_validated_line", {line_id = line.id, trial_id = trial.trial_id})
    assert.is_true(ready.ready)
  end)

  test("regional_route measures distance", function()
    local result = invoke("regional_route", {route_start = {x = 0, y = 0}, route_end = {x = 3, y = 4}})
    assert.are.equal(result.distance, 5)
  end)
end)
