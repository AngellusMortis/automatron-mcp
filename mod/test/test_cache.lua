local test_helpers = require("test.helpers")
-- helpers.table_to_json / helpers.json_to_table are Factorio's built-in
-- globals, the same ones control.lua's dispatch uses.
local dispatch = test_helpers.dispatch

describe("request cache", function()
  test("the same id twice returns the cached response", function()
    local request = helpers.table_to_json({id = "cache-test-1", operation = "ping", params = {}})
    local first = dispatch({parameter = request})
    local second = dispatch({parameter = request})
    assert.are.equal(second, first)
    -- a fresh dispatch of a new id re-runs and encodes a later tick
    local fresh = dispatch({parameter = helpers.table_to_json({id = "cache-test-2", operation = "ping", params = {}})})
    local decoded = helpers.json_to_table(second)
    local fresh_decoded = helpers.json_to_table(fresh)
    assert.is_true(fresh_decoded.tick >= decoded.tick, "fresh dispatch did not re-run")
  end)
end)
