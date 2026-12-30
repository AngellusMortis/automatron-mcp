-- settings.global[name] is a ModSetting table; assigning .value on it is a
-- no-op, so replace the whole entry instead (same as test_scopes.lua).
local function toggle(name, value)
  settings.global[name] = {value = value}
end

describe("token issuing settings", function()
  after_each(function()
    toggle("automatron-mcp-token-scopes", "admin,agent,chat,player,write")
    toggle("automatron-mcp-token-players", "")
  end)

  test("token-scopes defaults to all non-read scopes", function()
    assert.are.equal(
      settings.global["automatron-mcp-token-scopes"].value,
      "admin,agent,chat,player,write"
    )
  end)

  test("token-players defaults to empty (all players)", function()
    assert.are.equal(settings.global["automatron-mcp-token-players"].value, "")
  end)

  test("both settings are runtime-global string settings", function()
    for _, name in ipairs({"automatron-mcp-token-scopes", "automatron-mcp-token-players"}) do
      local setting = settings.global[name]
      assert.is_truthy(setting, "missing setting " .. name)
      assert.is_string(setting.value)
    end
  end)

  test("changing either setting is visible via settings.global", function()
    toggle("automatron-mcp-token-scopes", "player,write")
    assert.are.equal(
      settings.global["automatron-mcp-token-scopes"].value,
      "player,write"
    )
    toggle("automatron-mcp-token-players", "Alice,Bob")
    assert.are.equal(
      settings.global["automatron-mcp-token-players"].value,
      "Alice,Bob"
    )
  end)
end)
