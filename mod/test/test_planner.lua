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
end)
