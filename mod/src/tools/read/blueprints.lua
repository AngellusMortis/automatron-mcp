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
  for i = offset + 1, math.min(offset + limit, #output) do
    result[#result + 1] = bp.metadata(output[i].record, output[i].ref)
  end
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
  local tiles = record.get_blueprint_tiles()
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
  result.bounds = bp.bounds_of(entities, tiles, {x = 0, y = 0}, p.direction)
  if p.include_entities then
    ---@diagnostic disable-next-line: assign-type-mismatch
    result.entities = entities
    result.tiles = tiles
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
  local left, top, right, bottom = lt.x or 0, lt.y or 0, rb.x or 0, rb.y or 0
  local step, offset = p.step or 32, p.offset or 0
  assert(step >= 1 and offset >= 0, "Invalid search grid")
  local limit = math.min(p.limit or 200, 1000)
  -- grid rows and columns, and the total count, come from the area alone,
  -- so the loops can stop at limit instead of walking the whole grid.
  local rows = math.floor((bottom - top) / step) + 1
  local cols = math.floor((right - left) / step) + 1
  local total_grid_points = rows * cols
  -- the footprint only translates with the grid point, so compute it once.
  local origin = bp.bounds(record, {x = 0, y = 0}, p.direction)
  local result, scanned = {}, 0
  for index = offset, math.min(total_grid_points - 1, offset + limit - 1) do
    local x = left + (index % cols) * step
    local y = top + math.floor(index / cols) * step
    local box = {left_top = {x = origin.left_top.x + x, y = origin.left_top.y + y},
      right_bottom = {x = origin.right_bottom.x + x, y = origin.right_bottom.y + y}}
    -- limit = 1 and early skip: one rejecting count settles the site.
    local function rejects(filters)
      filters.area, filters.limit = box, 1
      return surface.count_entities_filtered(filters) > 0
    end
    local free = not rejects{force = p.force or "player"}
      and surface.count_tiles_filtered{area = box, collision_mask = "water_tile", limit = 1} == 0
      and not rejects{type = "cliff"}
    local resources = 0
    if free then
      resources = surface.count_entities_filtered{area = box, type = "resource"}
      if not p.allow_resources then free = resources == 0 end
    end
    if free then
      result[#result + 1] = {position = {x = x, y = y}, bounds = box,
        trees = surface.count_entities_filtered{area = box, type = "tree"}, resources = resources}
    end
    scanned = scanned + 1
  end
  return {sites = result, scanned = scanned, total_grid_points = total_grid_points,
    next_offset = offset + scanned < total_grid_points and offset + scanned or nil,
    note = "Candidate footprints only; validate the assembled plan and rail connections before applying."}
end

return {
  operations = operations,
}
