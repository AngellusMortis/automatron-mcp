local test_helpers = require("test.helpers")
-- helpers.table_to_json / helpers.json_to_table are Factorio's built-in
-- globals, the same ones control.lua's dispatch uses.
local dispatch = test_helpers.dispatch

describe("request cache", function()
  test("the same id twice returns the cached response for a mutating operation", function()
    local request = helpers.table_to_json({id = "cache-test-1", operation = "make_blueprint",
      params = {name = "cache-test", entities = {}}})
    local first = dispatch({parameter = request})
    local second = dispatch({parameter = request})
    assert.are.equal(second, first)
    -- a fresh dispatch of a new id runs again and mints a new job id
    local fresh = dispatch({parameter = helpers.table_to_json(
      {id = "cache-test-2", operation = "make_blueprint", params = {name = "cache-test", entities = {}}})})
    local decoded = helpers.json_to_table(second)
    local fresh_decoded = helpers.json_to_table(fresh)
    assert.is_true(fresh_decoded.result.id ~= decoded.result.id, "fresh dispatch did not re-run")
  end)

  test("a read with a repeated id runs again and leaves the cache as it was", function()
    local before = storage.automatron_mcp.cache and storage.automatron_mcp.cache["cache-read-1"] or nil
    local request = helpers.table_to_json({id = "cache-read-1", operation = "observe", params = {limit = 1}})
    local first = dispatch({parameter = request})
    -- change the world between dispatches: a cached response would be
    -- byte-identical, a re-run sees the new entity
    local a = test_helpers.agent()
    a.surface.create_entity{name = "wooden-chest",
      position = {x = a.position.x + 5, y = a.position.y + 5}, force = a.force}
    local second = dispatch({parameter = request})
    assert.is_true(first ~= second, "read returned the cached response")
    assert.is_nil(storage.automatron_mcp.cache["cache-read-1"], "read response entered the cache")
    assert.is_true(before == nil or storage.automatron_mcp.cache["cache-read-1"] == before)
  end)
end)
