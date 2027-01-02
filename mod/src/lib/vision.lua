local world = require("lib.world")

local DEFAULT_SIZE = 48
local MAX_SIZE = 96
local CHUNK_SIZE = 32

---@class VisionResult
---@field size integer
---@field center MapPosition
---@field rows string[]

-- entity type -> glyph; the plan's priority order, first match wins
---@type table<string, string>
local ENTITY_GLYPHS = {
  inserter = "i",
  ["item-request-proxy"] = "i",
  ["logistic-robot"] = "i",
  ["construction-robot"] = "i",
  container = "c",
  ["wooden-chest"] = "c",
  ["iron-chest"] = "c",
  ["steel-chest"] = "c",
  rail = "r",
  ["rail-signal"] = "S",
  ["rail-chain-signal"] = "S",
  ["transport-belt"] = "B",
  splitter = "B",
  ["underground-belt"] = "B",
  ["assembling-machine"] = "M",
  furnace = "D",
  ["mining-drill"] = "D",
}

---@param position MapPosition
---@return string
local function tile_key(position)
  ---@diagnostic disable-next-line: param-type-mismatch -- math.floor returns double? in the type defs
  return math.floor(position.x) .. "," .. math.floor(position.y)
end

---@param s AutomatronState
---@param p OperationParams
---@return VisionResult
local function vision(s, p)
  local target_surface = world.surface(s, p)
  local size = math.min(math.max(math.floor(p.size or DEFAULT_SIZE), 1), MAX_SIZE)
  local x = math.floor(p.x or 0)
  local y = math.floor(p.y or 0)
  local left = x - math.floor(size / 2)
  local top = y - math.floor(size / 2)
  local force = game.forces[p.force or (s.agent and s.agent.force.name) or "player"] or game.forces.player
  -- one scan for the whole grid: bucket entity glyphs, trees, enemies
  -- and ghosts by tile so no tile pays for its own lookup
  local area = {left_top = {x = left, y = top}, right_bottom = {x = left + size, y = top + size}}
  ---@type table<string, string>
  local entity_glyphs = {}
  ---@type table<string, boolean>
  local tree_tiles = {}
  ---@type table<string, boolean>
  local enemy_tiles = {}
  ---@type table<string, boolean>
  local ghost_tiles = {}
  for _, e in pairs(target_surface.find_entities_filtered{area = area}) do
    local key = tile_key(e.position)
    if e.type == "entity-ghost" then
      ghost_tiles[key] = true
    else
      local glyph = ENTITY_GLYPHS[e.type]
      if glyph and not entity_glyphs[key] then entity_glyphs[key] = glyph end
      if e.force and e.force.name ~= force.name then enemy_tiles[key] = true end
    end
  end
  for _, tree in pairs(target_surface.find_entities_filtered{type = "tree", area = area}) do
    tree_tiles[tile_key(tree.position)] = true
  end
  local rows = {}
  for row = top, top + size - 1 do
    local glyphs = {}
    for col = left, left + size - 1 do
      local key = tostring(col) .. "," .. tostring(row)
      local glyph
      local chunk = {x = math.floor(col / CHUNK_SIZE), y = math.floor(row / CHUNK_SIZE)}
      if not force.is_chunk_visible(target_surface, chunk) then
        -- fog of war is data: uncharted is ?, never a guess
        glyph = "?"
      else
        local tile = target_surface.get_tile(col, row)
        if tile.valid and (tile.name == "out-of-map"
            or tile.prototype.collision_mask == "water_tile") then
          glyph = "w"
        elseif entity_glyphs[key] then
          glyph = entity_glyphs[key]
        elseif tree_tiles[key] then
          glyph = "T"
        elseif enemy_tiles[key] then
          glyph = "E"
        elseif ghost_tiles[key] then
          glyph = "G"
        else
          glyph = "."
        end
      end
      glyphs[#glyphs + 1] = glyph
    end
    rows[#rows + 1] = table.concat(glyphs)
  end
  return {size = size, center = {x = x, y = y}, rows = rows}
end

return {
  vision = vision,
}
