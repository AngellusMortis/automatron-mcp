local helpers = require("test.helpers")
local invoke, agent = helpers.invoke, helpers.agent

-- Build a small two-entity layout in a free corner and capture it, so the
-- tests below exercise the real capture -> export -> import -> plan chain
-- instead of a fixture string. Offsets avoid the spots earlier tests use,
-- and the spots are cleared first so repeated fixtures stay idempotent.
local function fixture()
  local a = agent()
  for _, name in ipairs({"stone-furnace", "transport-belt"}) do
    local existing = a.surface.find_entities_filtered{name = name, area = {
      {x = a.position.x - 5, y = a.position.y - 5},
      {x = a.position.x - 1, y = a.position.y - 3}}}
    for _, entity in ipairs(existing) do entity.destroy() end
  end
  a.get_main_inventory().insert{name = "stone-furnace", count = 1}
  a.get_main_inventory().insert{name = "transport-belt", count = 1}
  invoke("place_entity", {item = "stone-furnace",
    position = {x = a.position.x - 4, y = a.position.y - 4}})
  invoke("place_entity", {item = "transport-belt",
    position = {x = a.position.x - 2, y = a.position.y - 4}})
  return invoke("blueprint_capture", {
    area = {{x = a.position.x - 5, y = a.position.y - 5},
            {x = a.position.x - 1, y = a.position.y - 3}},
    label = "test-layout"})
end

describe("blueprints", function()
  test("blueprint_capture records the entities in an area", function()
    local captured = fixture()
    assert.are.equal(captured.kind, "blueprint")
    assert.are.equal(captured.label, "test-layout")
    assert.are.equal(captured.captured_entities, 2)
    assert.are.equal(captured.entity_count, 2)
    assert.is_string(captured.ref)
  end)

  test("blueprint_export and blueprint_import round-trip", function()
    local captured = fixture()
    local exported = invoke("blueprint_export", {ref = captured.ref})
    assert.is_string(exported.data)
    assert.is_true(#exported.data > 10)
    local imported = invoke("blueprint_import", {data = exported.data})
    assert.are.equal(imported.kind, "blueprint")
    assert.are.equal(imported.entity_count, captured.entity_count)
    assert.are.equal(imported.label, captured.label)
  end)

  test("blueprint_import rejects an invalid string", function()
    local ok = pcall(invoke, "blueprint_import", {data = "not-a-blueprint"})
    assert.is_false(ok)
  end)

  test("blueprint_inspect counts entities and bounds", function()
    local captured = fixture()
    local inspected = invoke("blueprint_inspect", {ref = captured.ref, include_entities = true})
    assert.are.equal(inspected.counts["stone-furnace"], 1)
    assert.are.equal(inspected.counts["transport-belt"], 1)
    assert.are.equal(#inspected.entities, 2)
    assert.is_true(inspected.bounds.left_top.x < inspected.bounds.right_bottom.x)
    assert.is_true(inspected.bounds.left_top.y < inspected.bounds.right_bottom.y)
  end)

  test("blueprint_catalog lists stored blueprints and filters by query", function()
    local captured = fixture()
    local all = invoke("blueprint_catalog", {})
    assert.is_true(all.total >= 1)
    local found = false
    for _, entry in ipairs(all.blueprints) do
      if entry.ref == captured.ref then found = true end
    end
    assert.is_true(found, "captured blueprint missing from catalog")
    local filtered = invoke("blueprint_catalog", {query = "test-layout"})
    assert.is_true(filtered.total >= 1)
    local other = invoke("blueprint_catalog", {query = "no-such-label"})
    assert.are.equal(other.total, 0)
  end)

  test("find_sites scans a free area", function()
    local captured = fixture()
    local a = agent()
    local sites = invoke("find_sites", {ref = captured.ref,
      area = {left_top = {x = a.position.x + 8, y = a.position.y - 8},
              right_bottom = {x = a.position.x + 16, y = a.position.y + 8}},
      step = 4})
    assert.is_true(sites.scanned > 0)
    assert.is_true(#sites.sites > 0)
    assert.is_true(sites.scanned <= sites.total_grid_points)
  end)

  test("find_sites honors offset and limit in both directions", function()
    local captured = fixture()
    local a = agent()
    local area = {left_top = {x = a.position.x + 8, y = a.position.y - 8},
      right_bottom = {x = a.position.x + 24, y = a.position.y + 8}}
    for _, direction in ipairs({0, 4}) do
      local all = invoke("find_sites", {ref = captured.ref, area = area, step = 4, direction = direction})
      assert.are.equal(all.total_grid_points, 25)
      assert.are.equal(all.scanned, 25)
      assert.is_nil(all.next_offset)
      local page = invoke("find_sites", {ref = captured.ref, area = area, step = 4,
        direction = direction, offset = 5, limit = 7})
      assert.are.equal(page.scanned, 7)
      assert.are.equal(page.total_grid_points, 25)
      assert.are.equal(page.next_offset, 12)

      -- the free area makes every scanned point a site, so the page is
      -- exactly the tail of the full scan starting at offset 5.
      assert.are.equal(#all.sites, 25)
      assert.are.equal(#page.sites, 7)
      for i = 1, 7 do
        assert.are.equal(page.sites[i].position.x, all.sites[i + 5].position.x)
        assert.are.equal(page.sites[i].position.y, all.sites[i + 5].position.y)
        assert.are.equal(page.sites[i].bounds.left_top.x, all.sites[i + 5].bounds.left_top.x)
        assert.are.equal(page.sites[i].bounds.left_top.y, all.sites[i + 5].bounds.left_top.y)
      end
    end
  end)

  test("plan_create, plan_preview and plan_apply create ghosts", function()
    local captured = fixture()
    local a = agent()
    local plan = invoke("plan_create", {components = {
      {ref = captured.ref, position = {x = a.position.x + 20, y = a.position.y}}},
      label = "test-plan"})
    assert.is_string(plan.id)
    assert.are.equal(plan.status, "draft")
    assert.are.equal(#plan.components, 1)
    local preview = invoke("plan_preview", {plan_id = plan.id})
    assert.are.equal(preview.status, "preview")
    assert.are.equal(preview.created_ghosts, 0)
    local applied = invoke("plan_apply", {plan_id = plan.id, mode = "ghosts"})
    assert.are.equal(applied.status, "applied")
    assert.is_true(applied.created_ghosts >= 1)
    local ghosts = a.surface.find_entities_filtered{area = {
      {x = a.position.x + 19, y = a.position.y - 2},
      {x = a.position.x + 22, y = a.position.y + 2}}, type = "entity-ghost"}
    assert.is_true(#ghosts >= 1)
    -- a second apply is a no-op
    local again = invoke("plan_apply", {plan_id = plan.id, mode = "ghosts"})
    assert.are.equal(again.status, "already_applied")
    assert.are.equal(again.created_ghosts, 0)
  end)

  test("plan_create stores one copy for two components of one ref", function()
    local captured = fixture()
    local a = agent()
    local plan = invoke("plan_create", {components = {
      {ref = captured.ref, position = {x = a.position.x + 36, y = a.position.y}},
      {ref = captured.ref, position = {x = a.position.x + 40, y = a.position.y}}},
      label = "test-plan-shared"})
    assert.are.equal(#plan.components, 2)
    assert.are.equal(plan.components[1].ref, plan.components[2].ref)
    assert.are.equal(plan.components[1].bounds.left_top.x - plan.components[1].position.x,
      plan.components[2].bounds.left_top.x - plan.components[2].position.x)
    assert.are.equal(plan.components[1].bounds.right_bottom.y - plan.components[1].position.y,
      plan.components[2].bounds.right_bottom.y - plan.components[2].position.y)
  end)

  test("blueprint_catalog paging returns the same refs in the same order", function()
    local captured = fixture()
    local first = invoke("blueprint_catalog", {limit = 1})
    local second = invoke("blueprint_catalog", {limit = 1, offset = 1})
    assert.are.equal(first.total, second.total)
    assert.is_true(first.total >= 1)
    if first.total >= 2 then
      assert.is_false(first.blueprints[1].ref == second.blueprints[1].ref)
    end
    local all = invoke("blueprint_catalog", {})
    assert.are.equal(#all.blueprints, first.total)
    for i = 1, math.min(1, #all.blueprints) do
      assert.are.equal(all.blueprints[i].ref, first.blueprints[i].ref)
    end
    if #all.blueprints >= 2 then
      assert.are.equal(all.blueprints[2].ref, second.blueprints[1].ref)
    end
    local found = false
    for _, entry in ipairs(all.blueprints) do
      if entry.ref == captured.ref then found = true end
    end
    assert.is_true(found, "captured blueprint missing from catalog")
  end)

  test("plan_apply requires mode=ghosts", function()
    local captured = fixture()
    local plan = invoke("plan_create", {components = {
      {ref = captured.ref, position = {x = agent().position.x + 24, y = agent().position.y}}},
      label = "test-plan-mode"})
    local ok = pcall(invoke, "plan_apply", {plan_id = plan.id, mode = "build"})
    assert.is_false(ok)
  end)

  test("plan_inspect returns the stored plan", function()
    local captured = fixture()
    local plan = invoke("plan_create", {components = {
      {ref = captured.ref, position = {x = agent().position.x + 28, y = agent().position.y}}},
      label = "test-plan-inspect"})
    local inspected = invoke("plan_inspect", {plan_id = plan.id})
    assert.are.equal(inspected.id, plan.id)
    assert.are.equal(inspected.label, "test-plan-inspect")
  end)
end)
