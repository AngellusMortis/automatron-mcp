local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("world", function()
  test("world lists surfaces, players and forces", function()
    local result = invoke("world", {})
    assert.is_table(result.surfaces)
    assert.is_table(result.players)
    assert.is_table(result.forces)
    assert.is_number(result.tick)
    local nauvis = nil
    for _, surface in ipairs(result.surfaces) do
      if surface.name == "nauvis" then nauvis = surface end
    end
    assert.is_truthy(nauvis, "nauvis surface missing from world")
    assert.is_truthy(nauvis.index ~= nil)
  end)
end)
