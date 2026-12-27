local helpers = require("test.helpers")
local invoke, agent, until_true = helpers.invoke, helpers.agent, helpers.until_true

local function distance(a, b)
  return math.sqrt((a.x - b.x)^2 + (a.y - b.y)^2)
end

describe("move_to", function()
  test("move_to walks the engineer to the goal", function()
    local a = agent()
    local goal = {x = a.position.x + 10, y = a.position.y}
    local started = invoke("move_to", {x = goal.x, y = goal.y, within = 0.5, timeout = 120})
    assert.are.equal(started.status, "running")
    assert.is_string(started.action_id)
    until_true(function()
      return invoke("action_status", {action_id = started.action_id}).status == "succeeded"
    end, 60 * 120, function()
      assert.is_true(math.abs(agent().position.x - goal.x) <= 0.5)
    end)
  end)

  test("move_to routes around a belt wall instead of crossing it", function()
    local a = agent()
    local surface = a.surface
    -- a 3-tile belt wall between the agent and the goal, with a gap
    -- below so the only route is around it.
    local wall = {}
    for y = -1, 1 do
      wall[#wall + 1] = surface.create_entity{
        name = "transport-belt", position = {x = a.position.x + 5, y = a.position.y + y},
        force = a.force, direction = defines.direction.east}
    end
    local goal = {x = a.position.x + 10, y = a.position.y}
    local started = invoke("move_to", {x = goal.x, y = goal.y, within = 0.5, timeout = 120})
    assert.are.equal(started.status, "running")
    until_true(function()
      return invoke("action_status", {action_id = started.action_id}).status == "succeeded"
    end, 60 * 120, function()
      assert.is_true(math.abs(agent().position.x - goal.x) <= 0.5)
      local on_belt = surface.find_entities_filtered{position = agent().position, radius = 0.5,
        type = "transport-belt"}
      assert.are.equal(#on_belt, 0)
    end)
    for _, belt in ipairs(wall) do if belt.valid then belt.destroy() end end
  end)

  test("move_to succeeds when the path ends just outside within", function()
    -- the engine path ends anywhere within `within` of the goal, often
    -- right on the edge, so the last waypoint is walked onto rather than
    -- skipped early, leaving the character outside the tolerance.
    local a = agent()
    local goal = {x = a.position.x + 10, y = a.position.y}
    local started = invoke("move_to", {x = goal.x, y = goal.y, within = 0.5, timeout = 120})
    assert.are.equal(started.status, "running")
    until_true(function()
      return invoke("action_status", {action_id = started.action_id}).status == "succeeded"
    end, 60 * 120, function()
      assert.is_true(distance(agent().position, goal) <= 0.5)
    end)
  end)

  test("move_to rejects a second concurrent action", function()
    local first = invoke("move_to", {x = agent().position.x + 5, y = agent().position.y, timeout = 120})
    local ok = pcall(invoke, "move_to", {x = agent().position.x + 6, y = agent().position.y})
    assert.is_false(ok)
    invoke("cancel_action", {})
    until_true(function()
      return invoke("action_status", {action_id = first.action_id}).status == "cancelled"
    end, 60)
  end)
end)
