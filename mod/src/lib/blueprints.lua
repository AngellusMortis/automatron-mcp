
---@class BlueprintRecord
---@field ref string
---@field label string?
---@field kind string
---@field entity_count integer?
---@field cost (ItemWithQualityCount)[]?
---@field snap_to_grid integer?
---@field counts table<string, integer>?
---@field stations BlueprintStation[]?
---@field bounds SimpleBoundingBox?
---@field entities (BlueprintEntity)[]?
---@field tiles (Tile)[]?
---@field captured_entities integer?

---@class BlueprintStation
---@field name string
---@field position MapPosition
---@field direction integer

---@param fn fun(): any
---@return any
local function attempt(fn)
  local ok, value = pcall(fn)
  if ok then return value end
end

local function owned(s)
  if not s.blueprints or not s.blueprints.valid then s.blueprints = game.create_inventory(16) end
  return s.blueprints
end

local function allocate(s)
  local inv = owned(s)
  for i = 1, #inv do if not inv[i].valid_for_read then return inv[i], i end end
  local index = #inv + 1
  ---@diagnostic disable-next-line: param-type-mismatch, undefined-field
  inv.resize(#inv * 2)
  ---@diagnostic disable-next-line: undefined-field
  return inv[index], index
end

local function export(record)
  if record.object_name == "LuaRecord" then return record.export_record() end
  return record.export_stack()
end

local function children(record)
  if record.object_name == "LuaRecord" then return attempt(function() return record.contents end) end
  if record.valid_for_read and record.is_blueprint_book then
    return record.get_inventory(defines.inventory.item_main)
  end
end

local function resolve(s, ref)
  assert(type(ref) == "string", "A blueprint reference is required")
  local parts = {}
  for value in ref:gmatch("[^/]+") do parts[#parts + 1] = value end
  local record, index
  ---@diagnostic disable-next-line: undefined-field
  if parts[1] == "stored" then record, index = owned(s)[tonumber(parts[2])], 3
  ---@diagnostic disable-next-line: undefined-field
  elseif parts[1] == "game" then record, index = game.blueprints[tonumber(parts[2])], 3
  elseif parts[1] == "player" then
    ---@diagnostic disable-next-line: param-type-mismatch
    local player = assert(game.get_player(tonumber(parts[2])), "Player no longer exists")
    ---@diagnostic disable-next-line: undefined-field, param-type-mismatch
    record, index = player.blueprints[tonumber(parts[3])], 4
  elseif parts[1] == "inventory" then
    ---@diagnostic disable-next-line: param-type-mismatch
    local player = assert(game.get_player(tonumber(parts[2])), "Player no longer exists")
    ---@diagnostic disable-next-line: undefined-field, param-type-mismatch, need-check-nil
    record, index = player.get_main_inventory()[tonumber(parts[3])], 4
  end
  ---@diagnostic disable-next-line: unnecessary-assert
  assert(record and record.valid, "Blueprint reference no longer exists")
  ---@diagnostic disable-next-line: undefined-field, unnecessary-assert
  for i = index or 1, #parts do record = assert(children(record), "Reference is not a book")[tonumber(parts[i])] end
  ---@diagnostic disable-next-line: unnecessary-assert
  assert(record and record.valid, "Blueprint reference no longer exists")
  return record
end

---@param record LuaRecord
---@param ref string
---@return BlueprintRecord
local function metadata(record, ref)
  local book = children(record)
  ---@type BlueprintRecord
  local result = {ref = ref, label = attempt(function() return record.label end), kind = book and "book" or "blueprint"}
  if not book then
    result.entity_count = attempt(function() return record.get_blueprint_entity_count() end)
    result.cost = attempt(function() return record.cost_to_build end)
    result.snap_to_grid = attempt(function() return record.blueprint_snap_to_grid end)
  end
  return result
end

-- Collect only the ref and record; metadata reads the label, count
-- and cost again, so it runs for the returned page only.
local function visit(record, ref, output, query, recursive)
  if not record or not record.valid then return end
  if record.object_name ~= "LuaRecord" and not record.valid_for_read then return end
  local book = children(record)
  local count = not book and attempt(function() return record.get_blueprint_entity_count() end)
  if not book and not count then return end
  if query then
    local label = attempt(function() return record.label end)
    if not (label or ""):lower():find(query:lower(), 1, true) then return end
  end
  output[#output + 1] = {ref = ref, record = record}
  if book and recursive then
    if record.object_name == "LuaRecord" then
      for i, child in pairs(book) do visit(child, ref .. "/" .. i, output, query, recursive) end
    else
      for i = 1, #book do visit(book[i], ref .. "/" .. i, output, query, recursive) end
    end
  end
end

local function rotate(pos, direction)
  local turns = ((direction or 0) % 16) / 4
  assert(turns % 1 == 0, "Blueprint direction must be 0, 4, 8 or 12")
  local x, y = pos.x, pos.y
  for _ = 1, turns do x, y = -y, x end
  return {x = x, y = y}
end

local function bounds_of(entities, tiles, position, direction)
  local box = {left_top = {x = math.huge, y = math.huge}, right_bottom = {x = -math.huge, y = -math.huge}}
  local function include(pos, dx, dy)
    local p = rotate(pos, direction)
    box.left_top.x = math.min(box.left_top.x, p.x + position.x - dx)
    box.left_top.y = math.min(box.left_top.y, p.y + position.y - dy)
    box.right_bottom.x = math.max(box.right_bottom.x, p.x + position.x + dx)
    box.right_bottom.y = math.max(box.right_bottom.y, p.y + position.y + dy)
  end
  local half_extents = {}
  for _, entity in pairs(entities or {}) do
    local half = half_extents[entity.name]
    if not half then
      local proto = prototypes.entity[entity.name]
      local selection = proto and proto.selection_box
      ---@diagnostic disable: param-type-mismatch, need-check-nil
      half = {dx = selection and math.max(math.abs(selection.left_top.x), math.abs(selection.right_bottom.x)) or 0.5,
        dy = selection and math.max(math.abs(selection.left_top.y), math.abs(selection.right_bottom.y)) or 0.5}
      ---@diagnostic enable: param-type-mismatch, need-check-nil
      half_extents[entity.name] = half
    end
    local dx, dy = half.dx, half.dy
    if ((entity.direction or 0) + (direction or 0)) % 8 == 4 then dx, dy = dy, dx end
    include(entity.position, dx, dy)
  end
  for _, tile in pairs(tiles or {}) do include(tile.position, 0.5, 0.5) end
  assert(box.left_top.x ~= math.huge, "Blueprint is empty")
  return box
end

local function bounds(record, position, direction)
  return bounds_of(record.get_blueprint_entities(), record.get_blueprint_tiles(), position, direction)
end

return {
  owned = owned,
  allocate = allocate,
  export = export,
  children = children,
  resolve = resolve,
  metadata = metadata,
  visit = visit,
  rotate = rotate,
  bounds = bounds,
  bounds_of = bounds_of,
}
