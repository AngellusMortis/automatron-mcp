local helpers = require("test.helpers")
local invoke, dispatch = helpers.invoke, helpers.dispatch

describe("health (chengjiang 1.0.3)", function()
  test("health reports all checks passing", function()
    local result = invoke("health", {})
    assert.is_string(result.factorio_version)
    assert.are.equal(result.passed, result.total)
    assert.are.equal(result.failed, 0)
    assert.is_true(result.total > 0)
    for _, entry in ipairs(result.checks) do
      assert.is_true(entry.passed, entry.name .. ": " .. tostring(entry.detail))
    end
  end)

  test("/mcp health prints a verdict", function()
    local response = dispatch({player_index = 1, parameter = "health"})
    assert.is_nil(response)
    local json = dispatch({player_index = 1, parameter = "health json"})
    assert.is_nil(json)
  end)
end)
