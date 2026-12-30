local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("ping and help", function()
  test("ping reports version fields and a sorted capability list", function()
    local result = invoke("ping", {})
    assert.is_string(result.version)
    assert.are.equal(result.version, script.active_mods[script.mod_name])
    assert.is_string(result.factorio_version)
    assert.are.equal(result.factorio_version, script.active_mods.base)
    assert.are.equal(result.connected_players, 1)
    assert.are.same(result.capabilities, invoke("help", {}))
  end)

  test("help is sorted and lists every operation", function()
    local names = invoke("help", {})
    local sorted = {}
    for _, name in ipairs(names) do sorted[#sorted + 1] = name end
    table.sort(sorted)
    assert.are.same(sorted, names)
    for _, expected in ipairs({"ping", "help", "player_status", "respawn_player", "move_to",
      "mine_entity", "craft", "place_entity", "transfer_items", "entity_inventory",
      "configure_entity", "world"}) do
      local found = false
      for _, name in ipairs(names) do
        if name == expected then found = true break end
      end
      assert.is_true(found, "help is missing " .. expected)
    end
  end)
end)
