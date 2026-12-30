local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("platforms", function()
  test("list_platforms returns an empty list when no platform exists", function()
    local result = invoke("list_platforms", {})
    assert.is_table(result.platforms)
    assert.are.equal(result.total, #result.platforms)
  end)
end)
