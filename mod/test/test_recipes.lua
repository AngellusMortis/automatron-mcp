local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("recipes", function()
  test("find_recipes matches by ingredient", function()
    local result = invoke("find_recipes", {query = "iron-ore"})
    assert.is_true(result.total >= 1)
    assert.is_table(result.recipes)
  end)

  test("recipe_machines lists machines slowest first", function()
    local result = invoke("recipe_machines", {recipe = "iron-plate"})
    assert.are.equal(result.recipe, "iron-plate")
    assert.is_true(#result.machines >= 1)
    for i = 2, #result.machines do
      assert.is_true(result.machines[i].crafting_speed >= result.machines[i - 1].crafting_speed)
    end
  end)

  test("recipe_details expands per-minute rates", function()
    local result = invoke("recipe_details", {recipe = "iron-plate"})
    assert.are.equal(result.name, "iron-plate")
    assert.is_true(result.energy > 0)
    assert.is_true(#result.products >= 1)
    assert.is_true(result.products[1].per_minute > 0)
    assert.are.equal(result.main_product, "iron-plate")
  end)
end)
