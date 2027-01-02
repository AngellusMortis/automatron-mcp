local helpers = require("test.helpers")
local invoke = helpers.invoke

-- the harness runs headless on a lab-tile save, so entities are placed
-- on buildable tiles; tests clean up after themselves so the shared
-- save leaks no state between tests
describe("vision", function()
  test("size clamps at 96", function()
    local result = invoke("vision", {x = 0, y = 0, size = 500})
    assert.are.equal(result.size, 96)
    assert.are.equal(#result.rows, 96)
    assert.are.equal(#result.rows[1], 96)
  end)

  test("an uncharted chunk stays ? even with an entity", function()
    local agent = helpers.agent()
    local surface = agent.surface
    local far = {x = 100000, y = 100000}
    local entity = surface.create_entity{name = "iron-chest", position = far, force = agent.force}
    local result = invoke("vision", {x = far.x, y = far.y, size = 8, force = agent.force.name})
    for _, row in ipairs(result.rows) do
      assert.are.equal("????????", row)
    end
    entity.destroy()
  end)

  test("a known layout renders the expected glyphs", function()
    local agent = helpers.agent()
    local surface = agent.surface
    local base = {x = math.floor(agent.position.x), y = math.floor(agent.position.y)}
    local belt_pos = {x = base.x + 3, y = base.y}
    local chest_pos = {x = base.x + 4, y = base.y}
    local belt = surface.create_entity{name = "transport-belt", position = belt_pos, force = agent.force}
    local chest = surface.create_entity{name = "iron-chest", position = chest_pos, force = agent.force}
    local result = invoke("vision", {x = base.x, y = base.y, size = 16, force = agent.force.name})
    assert.are.equal(result.size, 16)
    -- the belt and chest glyphs appear somewhere in the grid
    local found_belt, found_chest = false, false
    for _, row in ipairs(result.rows) do
      if row:find("B", 1, true) then found_belt = true end
      if row:find("c", 1, true) then found_chest = true end
    end
    assert.is_true(found_belt)
    assert.is_true(found_chest)
    belt.destroy()
    chest.destroy()
  end)
end)
