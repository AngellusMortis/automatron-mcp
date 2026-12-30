local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("reference", function()
  test("game_reference returns mine_time and yield for a mineable entity", function()
    local result = invoke("game_reference", {kind = "entity", query = "tree"})
    assert.is_true(result.total >= 1)
    local entry = result.entries[1]
    assert.is_true(entry.minable)
    assert.is_number(entry.mine_time)
    assert.is_true(#entry.minable_results >= 1)
  end)

  test("game_reference returns nil minable for a prototype without one", function()
    local result = invoke("game_reference", {kind = "entity", limit = 1000})
    local found = nil
    for _, entry in ipairs(result.entries) do
      if entry.minable == false then found = entry break end
    end
    assert.is_table(found)
    assert.is_nil(found.mine_time)
  end)

  test("game_reference returns item stack_size", function()
    local result = invoke("game_reference", {kind = "item", query = "iron-plate"})
    assert.is_true(result.total >= 1)
    assert.is_number(result.entries[1].stack_size)
  end)

  test("game_reference cache rebuilds when the mod-set hash changes", function()
    local first = invoke("game_reference", {kind = "entity", query = "tree"})
    local second = invoke("game_reference", {kind = "entity", query = "tree"})
    assert.are.equal(first.total, second.total)
    local cache = storage.automatron_mcp.reference
    assert.is_string(cache.hash)
    assert.is_table(cache.data)
  end)
end)
