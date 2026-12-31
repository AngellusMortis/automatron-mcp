local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("snapshots", function()
  test("captures world state and lists it newest first", function()
    local first = invoke("snapshot_create", {label = "before"})
    assert.is_number(first.id)
    assert.are.equal(first.label, "before")
    assert.are.equal(first.kind, "manual")
    assert.is_number(first.tick)
    assert.is_table(first.entities)
    assert.is_table(first.researched)
    assert.is_table(first.produced)
    assert.is_table(first.consumed)
    local second = invoke("snapshot_create", {label = "after"})
    local listed = invoke("snapshot_list", {})
    assert.are.equal(listed.snapshots[1].id, second.id)
    assert.are.equal(listed.snapshots[2].id, first.id)
  end)

  test("diff compares two snapshots", function()
    local first = invoke("snapshot_create", {label = "a"})
    local second = invoke("snapshot_create", {label = "b"})
    local diff = invoke("snapshot_diff", {id = first.id, other_id = second.id})
    assert.are.equal(diff.from_id, first.id)
    assert.are.equal(diff.to_id, second.id)
    assert.is_table(diff.entities_added)
    assert.is_table(diff.entities_removed)
    assert.is_table(diff.research_completed)
    assert.is_table(diff.top_produced)
    assert.is_number(diff.minutes_elapsed)
  end)

  test("diff against now uses a live capture", function()
    local first = invoke("snapshot_create", {label = "a"})
    local diff = invoke("snapshot_diff", {id = first.id})
    assert.are.equal(diff.from_id, first.id)
    assert.is_number(diff.to_id)
  end)

  test("capture records researched technologies", function()
    local force = game.forces.player
    local tech = force.technologies["automation"]
    if not tech.researched then
      tech.researched = true
      local result = invoke("snapshot_create", {label = "researched"})
      assert.is_true(#result.researched >= 1)
      assert.is_true(result.researched[1] == "automation" or result.researched[2] == "automation")
      tech.researched = false
    end
  end)

  test("capture production totals match the statistics", function()
    local result = invoke("snapshot_create", {label = "production"})
    local stats = game.forces.player.get_item_production_statistics("nauvis")
    for name, amount in pairs(stats.input_counts) do
      if amount > 0 then
        assert.is_true((result.produced.nauvis[name] or 0) >= amount)
      end
    end
    for name, amount in pairs(stats.output_counts) do
      if amount > 0 then
        assert.is_true((result.consumed.nauvis[name] or 0) >= amount)
      end
    end
    for name in pairs(result.produced.nauvis) do
      assert.is_true(stats.input_counts[name] ~= nil and stats.input_counts[name] > 0)
    end
  end)

  test("snapshot_diff without other_id stores nothing", function()
    local first = invoke("snapshot_create", {label = "a"})
    local before = invoke("snapshot_list", {})
    invoke("snapshot_diff", {id = first.id})
    invoke("snapshot_diff", {id = first.id})
    local after = invoke("snapshot_list", {})
    assert.are.same(before.snapshots, after.snapshots)
  end)
end)
