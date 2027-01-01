local helpers = require("test.helpers")
local invoke = helpers.invoke

local function find_trigger(force, kind)
  for _, tech in pairs(force.technologies) do
    local trigger = tech.prototype.research_trigger
    if trigger and trigger.type == kind and tech.enabled and not tech.researched then
      return tech
    end
  end
  return nil
end

describe("research", function()
  test("research_status reports current, queue and available", function()
    local result = invoke("research_status", {})
    assert.is_number(result.progress)
    assert.is_table(result.queue)
    assert.is_table(result.available)
    for i = 2, #result.available do
      assert.is_true(result.available[i].cost <= result.available[i - 1].cost)
    end
  end)

  test("research_status reports one technology's blockers", function()
    local result = invoke("research_status", {technology = "automation-science-pack"})
    assert.are.equal(result.technology.name, "automation-science-pack")
    assert.is_table(result.technology.prerequisites)
    assert.is_table(result.technology.unmet)
  end)

  test("research_status reports craft-item trigger progress", function()
    local force = game.forces.player
    local tech = assert(find_trigger(force, "craft-item"), "no craft-item trigger tech")
    local trigger = tech.prototype.research_trigger
    storage.craft_totals = {}
    local result = invoke("research_status", {})
    local entry
    for _, candidate in ipairs(result.triggers) do
      if candidate.name == tech.name then entry = candidate end
    end
    assert.is_table(entry)
    local item = type(trigger.item) == "table" and trigger.item.name or trigger.item
    assert.are.equal(entry.item, item)
    assert.are.equal(entry.need, trigger.count or 1)
    assert.are.equal(entry.done, 0)
    assert.is_false(entry.researched)
    local detail = invoke("research_status", {technology = tech.name})
    assert.are.equal(detail.technology.trigger.name, tech.name)
  end)

  test("craft events advance trigger progress, capped at need", function()
    local force = game.forces.player
    local tech = assert(find_trigger(force, "craft-item"), "no craft-item trigger tech")
    local trigger = tech.prototype.research_trigger
    local need = trigger.count or 1
    storage.craft_totals = {}
    local item = type(trigger.item) == "table" and trigger.item.name or trigger.item
    local player = game.players[1]
    local stack = player and player.cursor_stack
    if stack then stack.set_stack({name = item, count = 1}) end
    for _ = 1, need do
      script.raise_event(defines.events.on_player_crafted_item, {
        player_index = 1,
        item_stack = stack,
        recipe = game.forces.player.recipes[item] or nil,
      })
    end
    local result = invoke("research_status", {})
    local entry
    for _, candidate in ipairs(result.triggers) do
      if candidate.name == tech.name then entry = candidate end
    end
    assert.is_table(entry)
    assert.are.equal(entry.done, need)
    local item = type(trigger.item) == "table" and trigger.item.name or trigger.item
    local stack = game.players[1] and game.players[1].cursor_stack
    if stack then stack.set_stack({name = item, count = 1}) end
    script.raise_event(defines.events.on_player_crafted_item, {
      player_index = 1,
      item_stack = stack,
      recipe = game.forces.player.recipes[item] or nil,
    })
    local again = invoke("research_status", {})
    for _, candidate in ipairs(again.triggers) do
      if candidate.name == tech.name then assert.are.equal(candidate.done, need) end
    end
  end)

  test("trigger entries disappear once researched; kill-entity triggers are absent", function()
    local force = game.forces.player
    local tech = assert(find_trigger(force, "craft-item"), "no craft-item trigger tech")
    storage.craft_totals = {}
    force.technologies[tech.name].researched = true
    local result = invoke("research_status", {})
    for _, candidate in ipairs(result.triggers) do
      assert.is_false(candidate.name == tech.name)
    end
    local kill = find_trigger(force, "kill-entity")
    if kill then
      for _, candidate in ipairs(result.triggers) do
        assert.is_false(candidate.name == kill.name)
      end
    end
  end)

  test("research_status tolerates missing storage.craft_totals", function()
    storage.craft_totals = nil
    local result = invoke("research_status", {})
    assert.is_table(result.triggers)
    for _, entry in ipairs(result.triggers) do assert.are.equal(entry.done, 0) end
  end)
end)
