local helpers = require("test.helpers")
local invoke = helpers.invoke

local function find_item(node, name)
  if node.item == name then return node end
  for _, child in ipairs(node.ingredients or {}) do
    local found = find_item(child, name)
    if found then return found end
  end
end

describe("plan_production", function()
  test("plan_production plans iron plate from iron ore", function()
    local result = invoke("plan_production", {item = "iron-plate", rate = 10})
    assert.are.equal(result.item, "iron-plate")
    assert.are.equal(result.rate, 10)
    assert.is_true(result.feasible)
    assert.are.equal(result.tree.recipe, "iron-plate")
    local ore = find_item(result.tree, "iron-ore")
    assert.is_truthy(ore, "iron-ore missing from the tree")
    assert.are.equal(ore.source, "resource")
    assert.are.equal(ore.resource, "iron-ore")
  end)

  test("plan_production plans iron gear wheel through iron plate", function()
    local result = invoke("plan_production", {item = "iron-gear-wheel", rate = 10})
    assert.are.equal(result.tree.recipe, "iron-gear-wheel")
    assert.is_truthy(find_item(result.tree, "iron-plate"), "iron-plate missing from the tree")
    assert.is_truthy(find_item(result.tree, "iron-ore"), "iron-ore missing from the tree")
    assert.is_table(result.research)
    assert.is_table(result.tree.machines)
  end)

  test("production_sample returns a delta", function()
    local result = invoke("production_sample", {item = "iron-plate"})
    assert.are.equal(result.item, "iron-plate")
    assert.is_number(result.produced)
    assert.is_number(result.consumed)
  end)

  test("plan_production returns the same result twice", function()
    local first = invoke("plan_production", {item = "iron-plate", rate = 10})
    local second = invoke("plan_production", {item = "iron-plate", rate = 10})
    assert.are.equal(first.feasible, second.feasible)
    assert.are.equal(first.tree.recipe, second.tree.recipe)
    assert.is_truthy(find_item(second.tree, "iron-ore"))
  end)

  test("belt_route returns segments", function()
    local result = invoke("belt_route", {from_position = {x = 0, y = 0}, to_position = {x = 4, y = 0}})
    assert.are.equal(result.length, 4)
    assert.are.equal(#result.segments, 4)
  end)
end)
