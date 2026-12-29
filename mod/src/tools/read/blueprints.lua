local bp = require("lib.blueprints")
local world = require("lib.world")
local operations = {}

---@class BlueprintCatalogResult
---@field blueprints BlueprintRecord[]
---@field total integer
---@field next_offset integer?

---@param s AutomatronState
---@param p OperationParams
---@return BlueprintCatalogResult
operations.blueprint_catalog = function(s, p)
  local output = {}
  local recursive = p.recursive or p.query ~= nil
  if p.ref then bp.visit(bp.resolve(s, p.ref), p.ref, output, p.query, true)
  else
    for i, record in pairs(game.blueprints) do bp.visit(record, "game/" .. i, output, p.query, recursive) end
    for _, player in pairs(game.players) do
      for i, record in pairs(player.blueprints) do
        bp.visit(record, "player/" .. player.index .. "/" .. i, output, p.query, recursive)
      end
      local inv = player.get_main_inventory()
      if inv then
        for i = 1, #inv do
          bp.visit(inv[i], "inventory/" .. player.index .. "/" .. i, output, p.query, recursive)
        end
      end
    end
    local inv = bp.owned(s)
    for i = 1, #inv do bp.visit(inv[i], "stored/" .. i, output, p.query, recursive) end
  end
  table.sort(output, function(a, b) return a.ref < b.ref end)
  local result, offset, limit = {}, p.offset or 0, math.min(p.limit or 100, 1000)
  for i = offset + 1, math.min(offset + limit, #output) do result[#result + 1] = output[i] end
  return {blueprints = result, total = #output,
          next_offset = offset + limit < #output and offset + limit or nil}
end

---@class BlueprintExportResult
---@field data string

---@param s AutomatronState
---@param p OperationParams
---@return BlueprintExportResult
operations.blueprint_export = function(s, p)
  return {data = bp.export(bp.resolve(s, p.ref))}
end

---@param s AutomatronState
---@param p OperationParams
---@return BlueprintRecord
operations.blueprint_inspect = function(s, p)
  local ref = assert(p.ref, "A blueprint reference is required")
  local record = bp.resolve(s, ref)
  local result = bp.metadata(record, ref)
  if result.kind == "book" then return result end
  local entities = record.get_blueprint_entities() or {}
  local counts, stations = {}, {}
  for _, entity in pairs(entities) do
    counts[entity.name] = (counts[entity.name] or 0) + 1
    if entity.station then
      stations[#stations + 1] = {
        name = entity.station,
        position = entity.position,
        direction = entity.direction,
      }
    end
  end
  result.counts, result.stations = counts, stations
  result.bounds = bp.bounds(record, {x = 0, y = 0}, p.direction)
  if p.include_entities then
    ---@diagnostic disable-next-line: assign-type-mismatch
    result.entities = entities
    result.tiles = record.get_blueprint_tiles()
  end
  return result
end

---@class AreaInput
---@field left_top MapPosition?
---@field right_bottom MapPosition?
---@field [1] number[]?
---@field [2] number[]?

---@class FindSitesResult
---@field sites FindSite[]
---@field scanned integer
---@field total_grid_points integer
---@field next_offset integer?
---@field note string

---@class FindSite
---@field position MapPosition
---@field bounds SimpleBoundingBox
---@field trees integer
---@field resources integer

---@param s AutomatronState
---@param p OperationParams
---@return FindSitesResult
operations.find_sites = function(s, p)
  local record = bp.resolve(s, p.ref)
  local surface = world.surface(s, p)
  local area = assert(p.area, "Search area is required")
  ---@type AreaInput
  ---@diagnostic disable-next-line: assign-type-mismatch -- p.area may be struct or array form
  local area_input = area
  local first, second = area_input[1], area_input[2]
  local lt, rb = area_input.left_top or {x = assert(assert(first)[1]), y = assert(assert(first)[2])},
    area_input.right_bottom or {x = assert(assert(second)[1]), y = assert(assert(second)[2])}
  local step, offset = p.step or 32, p.offset or 0
  assert(step >= 1 and offset >= 0, "Invalid search grid")
  local result, scanned, index = {}, 0, 0
  local limit = math.min(p.limit or 200, 1000)
  for y = lt.y, rb.y, step do
    for x = lt.x, rb.x, step do
      if index >= offset and scanned < limit then
        local box = bp.bounds(record, {x = x, y = y}, p.direction)
        local occupied = surface.count_entities_filtered{area = box, force = p.force or "player"}
        local water = surface.count_tiles_filtered{area = box, collision_mask = "water_tile"}
        local resources = surface.count_entities_filtered{area = box, type = "resource"}
        local cliffs = surface.count_entities_filtered{area = box, type = "cliff"}
        if occupied == 0 and water == 0 and cliffs == 0 and (p.allow_resources or resources == 0) then
          result[#result + 1] = {position = {x = x, y = y}, bounds = box,
            trees = surface.count_entities_filtered{area = box, type = "tree"}, resources = resources}
        end
        scanned = scanned + 1
      end
      index = index + 1
    end
  end
  return {sites = result, scanned = scanned, total_grid_points = index,
    next_offset = offset + scanned < index and offset + scanned or nil,
    note = "Candidate footprints only; validate the assembled plan and rail connections before applying."}
end

return {
  operations = operations,
}
