local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("chemistry", function()
  test("fluid_ports reads a recipe's fluid inputs and outputs", function()
    local result = invoke("fluid_ports", {recipe = "advanced-oil-processing", machine = "oil-refinery"})
    assert.are.equal(result.recipe, "advanced-oil-processing")
    assert.are.equal(result.machine, "oil-refinery")
    assert.is_table(result.inputs)
    assert.is_table(result.outputs)
    assert.is_table(result.connections)
  end)

  test("compile_chemical_cell sizes a cell for a rate", function()
    local cell = invoke("compile_chemical_cell", {recipe = "advanced-oil-processing", machine = "oil-refinery",
      product = "petroleum-gas", rate = 60})
    assert.is_number(cell.id)
    assert.is_number(cell.machines)
    assert.is_true(cell.machines >= 1)
    assert.are.equal(cell.product, "petroleum-gas")
  end)

  test("test_chemical_cell reports byproduct sinks", function()
    local cell = invoke("compile_chemical_cell", {recipe = "advanced-oil-processing", machine = "oil-refinery",
      product = "petroleum-gas", rate = 60, sinks = {["heavy-oil"] = "convert", ["light-oil"] = "convert"}})
    local result = invoke("test_chemical_cell", {cell_id = cell.id, seconds = 60})
    assert.are.equal(result.cell_id, cell.id)
    assert.is_table(result.issues)
  end)
end)
