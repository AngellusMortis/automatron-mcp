local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("research", function()
  test("research_status reports current, queue and available", function()
    local result = invoke("research_status", {})
    assert.is_number(result.progress)
    assert.is_table(result.queue)
    assert.is_table(result.available)
    for i = 2, #result.available do
      assert.is_true(result.available[i].cost <= result.available[i - 1].cost)
    end
  end)

  test("research_status reports one technology's blockers", function()
    local result = invoke("research_status", {technology = "automation-science-pack"})
    assert.are.equal(result.technology.name, "automation-science-pack")
    assert.is_table(result.technology.prerequisites)
    assert.is_table(result.technology.unmet)
  end)
end)
