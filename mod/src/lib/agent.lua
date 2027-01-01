local world = require("lib.world")
local scopes = require("lib.scopes")
local locale = require("lib.locale")

local RESPAWN_DELAY = 5 * 60
local RESPAWN_RETRY = 60
local MAP_LIMIT = 1000000
local UINT32_MAX = 4294967295
local MAX_EXACT_INTEGER = 9007199254740991
-- Resolved lazily: the default name is localised, the nameplate may be
-- renamed by a player. name_tag takes a plain string, so resolve once
-- when the nameplate is created.
local function default_name()
  local text = locale.t("automatron-mcp-engineer")
  if type(text) == "table" then
    -- LocalisedString tables are resolved by the engine for GUI and
    -- print; name_tag needs the raw string.
    text = "Automatron"
  end
  return text
end
-- 38/255 is dark gray; the engine stores color channels as uint8, so
-- only 0-255 values survive a round trip through LuaEntity.color.
local DEFAULT_COLOR = {r = 38, g = 38, b = 38}
local MAX_NAME_LENGTH = 40
-- signal-dot is the player dot; it marks the engineer as a player-like
-- presence rather than a generic map marker.
local CHART_TAG_ICON = {type = "virtual", name = "signal-dot"}

local function nameplate(s)
  if not s.nameplate then
    s.nameplate = {name = default_name(), color = {r = DEFAULT_COLOR.r, g = DEFAULT_COLOR.g, b = DEFAULT_COLOR.b}}
  end
  return s.nameplate
end

local function is_alive(s)
  return s.agent and s.agent.valid and s.agent.health > 0
end

local function alive(s)
  assert(is_alive(s), "AI character is absent or dead; waiting for respawn or use respawn_player")
  return s.agent
end

local function apply_nameplate(s)
  if is_alive(s) then
    local plate = nameplate(s)
    s.agent.name_tag = plate.name
    s.agent.color = {r = plate.color.r / 255, g = plate.color.g / 255, b = plate.color.b / 255, a = 1}
  end
end

-- The engineer is a bare entity, so the engine never charts around it:
-- without this the human keeps fog of war over everything it does.
-- A human charts whole chunks, not a disc: measured live in 2.1.28, a
-- player charts the 5x5 chunks around their own (two chunks in every
-- direction), i.e. a disc of radius 64 tiles snapped to chunk
-- boundaries. There is no chart_radius field to read, so chart the
-- same 64-tile disc snapped to chunk boundaries (32 tiles).
local CHART_RADIUS = 64
local function chart_around(s)
  if not is_alive(s) then return end
  local a = s.agent
  local radius = CHART_RADIUS
  local left = math.floor((a.position.x - radius) / 32) * 32
  local top = math.floor((a.position.y - radius) / 32) * 32
  local right = math.floor((a.position.x + radius) / 32) * 32 + 32
  local bottom = math.floor((a.position.y + radius) / 32) * 32 + 32
  a.force.chart(a.surface, {{x = left, y = top}, {x = right, y = bottom}})
end

-- A bare LuaEntity only draws its name_tag when a player controls it,
-- so the engineer gets a chart tag instead: it shows on the map and
-- minimap for every player, and follows the engineer. The tag is
-- stored in storage by tag_number so it survives save/load; the
-- engine drops it automatically when its chunk leaves the chart.
local function refresh_chart_tag(s)
  if not is_alive(s) then return end
  local a, plate = s.agent, nameplate(s)
  if s.chart_tag and s.chart_tag.valid then
    s.chart_tag.position, s.chart_tag.text, s.chart_tag.icon = a.position, plate.name, CHART_TAG_ICON
    return
  end
  -- A stale tag outlives its reference (spawn clears it), so remove
  -- every tag at the engineer before adding one: find_chart_tags
  -- would otherwise return the old one and the new one.
  for _, tag in ipairs(a.force.find_chart_tags(a.surface, {{a.position.x - 1, a.position.y - 1},
    {a.position.x + 1, a.position.y + 1}})) do
    tag.destroy()
  end
  s.chart_tag = a.force.add_chart_tag(a.surface, {position = a.position, text = plate.name, icon = CHART_TAG_ICON})
end

-- The character prototype only lists is_object/player/train, which lets
-- request_path walk over object-layer entities such as transport belts,
-- pipes and rails. Add the object layer so the engine routes around
-- factory floors instead of crossing them.
local function path_collision_mask(a)
  local proto = a.prototype and a.prototype.collision_mask
  local mask = {}
  if proto then
    for k, v in pairs(proto) do mask[k] = v end
  end
  local layers = {}
  if proto and proto.layers then
    for k, v in pairs(proto.layers) do layers[k] = v end
  end
  layers.object = true
  mask.layers = layers
  return mask
end

local function move_waypoint(action)
  if not action.path then return nil end
  local waypoint = action.path[action.path_index]
  return waypoint and waypoint.position or action.goal
end

---@class MoveProgress
---@field phase string
---@field waypoint_index integer
---@field waypoint_count integer
---@field waypoint MapPosition?
---@field last_progress_tick integer
---@field reason_code string?

---@param action AgentActionRecord
---@return MoveProgress
local function move_progress(action)
  local progress = action.progress or {}
  return {phase = progress.phase or (action.path and "walking" or "path_pending"),
    waypoint_index = action.path_index or 0, waypoint_count = action.path and #action.path or 0,
    waypoint = move_waypoint(action), last_progress_tick = progress.last_progress_tick or action.started_tick,
    reason_code = progress.reason_code}
end

local function stop(s, status, detail)
  if is_alive(s) then
    s.agent.walking_state = {walking = false, direction = defines.direction.north}
    s.agent.mining_state = {mining = false}
    s.agent.shooting_state = {state = defines.shooting.not_shooting, position = s.agent.position}
  end
  if s.action then
    if s.action.type == "move" then
      local progress = move_progress(s.action)
      if status == "succeeded" then
        progress.last_progress_tick = game.tick
        if s.action.path then progress.phase = "walking" end
      end
      progress.reason_code = detail == "No path" and "no_path" or
        detail == "Pathfinder is busy" and "pathfinder_busy" or
        detail == "Action time elapsed" and "timeout" or
        status == "cancelled" and "cancelled" or nil
      s.action.progress = progress
    end
    s.action.status, s.action.detail = status, detail
    s.action.finished_tick = game.tick
    s.last_action = s.action
    s.action = nil
  end
end

local function spawn(s)
  local surface = game.surfaces.nauvis or game.surfaces[1]
  local force = game.forces.player
  if not surface or not force then return nil, "Player force or spawn surface is unavailable" end
  local pos = surface.find_non_colliding_position("character", force.get_spawn_position(surface), 32, 0.5)
  if not pos then return nil, "No free space for the AI character near spawn" end
  local character = surface.create_entity{name = "character", position = pos, force = force}
  if not character then return nil, "Could not create AI character" end
  s.agent, s.spawned = character, true
  s.chart_tag = nil
  apply_nameplate(s)
  chart_around(s)
  refresh_chart_tag(s)
  s.respawn_tick, s.respawn_error = nil, nil
  return character
end

local function schedule_respawn(s)
  stop(s, "failed", "Character died")
  -- Do not touch inventories, corpses, loot or player controllers. All callers
  -- resolve this shared reference again after the empty replacement is created.
  s.agent = nil
  s.respawn_tick = s.respawn_tick or (game.tick + RESPAWN_DELAY)
end

local function entity_died(s, event)
  if event.entity == s.agent then schedule_respawn(s) end
end

local function initialize(s)
  if not scopes.enabled("player") then return end
  if is_alive(s) then
    apply_nameplate(s)
    chart_around(s)
    refresh_chart_tag(s)
    s.spawned = true
    s.respawn_tick, s.respawn_error = nil, nil
  elseif s.spawned or s.respawn_tick then
    -- Existing saves can contain spawned=true with an invalid character.
    schedule_respawn(s)
  else
    local character, err = spawn(s)
    if not character then
      s.spawned, s.respawn_error = true, err
      s.respawn_tick = game.tick + RESPAWN_RETRY
    end
  end
end

local function distance(a, b)
  return math.sqrt((a.x - b.x)^2 + (a.y - b.y)^2)
end

local function same_position(a, b)
  return a.x == b.x and a.y == b.y
end

local function positive_integer(value, max)
  return type(value) == "number" and value > 0 and value <= max and value % 1 == 0
end

local function map_position(value, field)
  assert(type(value) == "table", field .. " must be a position")
  local x, y = value.x, value.y
  if x == nil and y == nil then x, y = value[1], value[2] end
  assert(type(x) == "number" and math.abs(x) <= MAP_LIMIT and
    type(y) == "number" and math.abs(y) <= MAP_LIMIT, field .. " is outside map bounds or not numeric")
  return {x = x, y = y}
end

local function target_at_position(surface, character, name, pos)
  if name then return surface.find_entity(name, pos) end
  local resource
  for _, candidate in pairs(surface.find_entities_filtered{position = pos}) do
    if candidate ~= character then
      if candidate.type ~= "resource" then return candidate end
      resource = candidate
    end
  end
  return resource
end

local function target(s, p)
  local character = alive(s)
  local entity
  if p.unit_number then entity = world.target(s, p) end
  if not entity and p.position then
    local surface = game.surfaces[p.surface or character.surface.name]
    ---@diagnostic disable-next-line: unnecessary-assert
    assert(surface, "Unknown surface")
    entity = target_at_position(surface, character, p.name, p.position)
  end
  ---@diagnostic disable-next-line: unnecessary-assert
  assert(entity and entity.valid, "Target no longer exists")
  assert(entity.surface == character.surface, "Target is on another surface")
  assert(character.can_reach_entity(entity), "Target is outside interaction reach")
  return entity, character
end

local function begin(s, kind, p)
  assert(not s.action, "Another action is running; inspect or cancel it first")
  -- starting an action is itself controller activity; stamp the heartbeat
  -- or tick cancels the action on its first tick when no dispatch has
  -- refreshed it since the last action.
  s.heartbeat = game.tick
  s.next_action = (s.next_action or 0) + 1
  local action = {id = tostring(s.next_action), type = kind, status = "running",
                  started_tick = game.tick, deadline = game.tick + 60 * (p.timeout or 120)}
  s.action = action
  return action
end

local function path_finished(s, e)
  local action = s.action
  if not action or action.type ~= "move" or e.id ~= action.path_request then return end
  if e.path and #e.path > 0 then
    action.path, action.path_index = e.path, 1
    action.progress = {phase = "walking", waypoint_index = 1, last_progress_tick = game.tick}
    ---@diagnostic disable-next-line: assign-type-mismatch
    action.progress_best = is_alive(s) and distance(s.agent.position, move_waypoint(action)) or nil
  else stop(s, "failed", e.try_again_later and "Pathfinder is busy" or "No path") end
end

---@class StandCandidate
---@field position MapPosition
---@field standable boolean
---@field in_reach boolean
---@field reach_is_estimate boolean
---@field path_checked boolean

---@param a LuaEntity
---@param pos MapPosition?
---@param same_surface boolean
---@param in_reach boolean
---@param estimate boolean
---@return StandCandidate?
local function stand_candidate(a, pos, same_surface, in_reach, estimate)
  if not pos then return nil end
  -- can_place_entity sees the engineer too; only the exact current position
  -- is already known to be occupied by this character.
  local standable = same_surface and (same_position(a.position, pos) or
    a.surface.can_place_entity{name = a.name, position = pos, force = a.force})
  return {position = pos, standable = standable, in_reach = same_surface and in_reach,
          reach_is_estimate = estimate, path_checked = false}
end

local function in_build_reach(a, from, pos)
  return distance(from, pos) <= a.build_distance
end

local function requested_surface_matches(a, surface)
  assert(surface == nil or type(surface) == "string", "surface must be a name")
  return surface == nil or surface == a.surface.name
end

---@param p OperationParams
local function check_placement(s, a, p)
  ---@diagnostic disable-next-line: unnecessary-assert
  local item = assert(prototypes.item[p.item], "Unknown item prototype")
  ---@diagnostic disable-next-line: undefined-field -- place_result is on the item prototype
  local prototype = assert(item.place_result, "Item does not place an entity; use native blueprints for tiles")
  local pos = map_position(p.position, "position")
  local dir = p.direction
  if dir == nil then dir = 0 end
  assert(type(dir) == "number" and dir >= 0 and dir <= 15 and dir % 1 == 0, "Invalid direction")
  local underground = p.underground_type
  assert(underground == nil or underground == "input" or underground == "output", "Invalid underground_type")
  local quality = p.quality
  if quality == nil then quality = "normal" end
  assert(type(quality) == "string", "quality must be a name")
  local stack = {name = p.item, count = 1, quality = quality}
  ---@diagnostic disable-next-line: undefined-field -- EntityPrototype.name
  local args = {name = prototype.name, position = pos, force = a.force, direction = dir,
                quality = quality, type = underground}
  local same_surface = requested_surface_matches(a, p.surface)
  local checks = {idle = not s.action, same_surface = same_surface,
    reach = same_surface and in_build_reach(a, a.position, pos),
    stock = a.get_item_count(stack) > 0,
    placement = same_surface and a.surface.can_place_entity(args)}
  local reason = not checks.idle and "action_running" or not same_surface and "wrong_surface" or
    not checks.stock and "missing_item" or not checks.placement and "placement_blocked" or
    not checks.reach and "out_of_reach" or "ok"
  return checks, reason, args, stack
end

local placement_errors = {
  action_running = "Another action is running",
  wrong_surface = "Position is on another surface",
  missing_item = "Item is missing from the AI inventory",
  placement_blocked = "Placement is blocked",
  out_of_reach = "Position is outside building reach",
}

local function inventory(entity, index)
  -- containers have no main inventory; their storage is defines.inventory.chest
  if not index and entity.type == "container" then
    return assert(entity.get_inventory(defines.inventory.chest), "No chest inventory")
  end
  if not index then return assert(entity.get_main_inventory(), "No main inventory") end
  local id = type(index) == "number" and index or defines.inventory[index]
  ---@diagnostic disable-next-line: unnecessary-assert
  assert(id, "Unknown inventory index")
  local inv = entity.get_inventory(id)
  if inv then return inv end
  -- Detailed records name inventories by LuaInventory.name (e.g. chest),
  -- which is not a defines.inventory key.
  for _, candidate_id in pairs(defines.inventory) do
    local candidate = entity.get_inventory(candidate_id)
    if candidate and candidate.name == index then return candidate end
  end
  error("This entity has no such inventory")
end

---@param p OperationParams
---@param allow_position_only boolean?
local function transfer_target(_s, a, p, allow_position_only)
  local id, name = p.unit_number, p.name
  ---@type MapPosition|nil
  local pos = nil
  if id ~= nil then assert(positive_integer(id, MAX_EXACT_INTEGER), "Invalid unit_number") end
  assert(name == nil or type(name) == "string", "name must be a prototype name")
  if p.position ~= nil then pos = map_position(p.position, "position") end
  -- Preview requires an exact selector; keep transfer's legacy position-only lookup.
  assert(id or (pos and (name or allow_position_only)), "unit_number or name/position is required")
  if not requested_surface_matches(a, p.surface) then return nil, "wrong_surface" end

  local entity
  if id then
    entity = world.by_unit_number(id)
    -- An ID is authoritative. Hints must agree; never fall back to a new
    -- entity that now occupies the old position.
  else
    entity = target_at_position(a.surface, a, name, pos)
  end
  if not entity or not entity.valid then return nil, "target_missing" end
  if entity.surface ~= a.surface then return entity, "wrong_surface" end
  -- A human's inventory lives on their character (or corpse): taking
  -- from it would be stealing, not playing like a player.
  if entity.type == "character-corpse" or (entity.type == "character" and entity ~= a) then
    return entity, "human_player"
  end
  if id and (entity.unit_number ~= id or (name and entity.name ~= name) or
    (pos and not same_position(entity.position, pos))) then
    return nil, "target_missing"
  end
  return entity, a.can_reach_entity(entity) and "ok" or "out_of_reach"
end

local transfer_target_errors = {
  target_missing = "Target no longer exists",
  wrong_surface = "Target is on another surface",
  out_of_reach = "Target is outside interaction reach",
  human_player = "Target is a human player's character",
}

local function tick(s)
  -- Disabling the player scope removes the engineer outright, not just
  -- its ticking: destroying it clears its action, nameplate and chart
  -- tag. Re-enabling respawns it through initialize.
  if not scopes.enabled("player") then
    if is_alive(s) then
      stop(s, "cancelled", "Player scope disabled")
      s.agent.destroy()
    end
    if s.chart_tag and s.chart_tag.valid then s.chart_tag.destroy() end
    s.agent, s.chart_tag, s.spawned, s.respawn_tick = nil, nil, false, nil
    return
  end
  if not s.spawned and not s.respawn_tick then initialize(s) end
  if not is_alive(s) then
    schedule_respawn(s)
    if game.tick >= s.respawn_tick then
      local character, err = spawn(s)
      if not character then
        s.respawn_error, s.respawn_tick = err, game.tick + RESPAWN_RETRY
      end
    end
    return
  end
  -- Keep the chart tag on the engineer and the fog cleared around it;
  -- 30 ticks is plenty for a marker and a walking character.
  if game.tick % 30 == 0 then
    refresh_chart_tag(s)
    chart_around(s)
  end
  local action = s.action
  if not action then return end
  local a = s.agent
  if game.tick - (s.heartbeat or action.started_tick) > 600 then
    if action.type == "craft" then
      while a.crafting_queue and #a.crafting_queue > 0 do
        a.cancel_crafting{index = 1, count = a.crafting_queue[1].count}
      end
    end
    stop(s, "cancelled", "Controller heartbeat expired") return
  end
  if game.tick > action.deadline then
    stop(s, action.type == "shoot" and "succeeded" or "failed", "Action time elapsed") return
  end
  if action.type == "move" then
    if distance(a.position, action.goal) <= action.within then stop(s, "succeeded") return end
    if not action.path then return end
    -- an engine route ends anywhere within `within` of the goal, often
    -- right on the edge, so the last waypoint is walked onto rather than
    -- skipped early, which would leave the character outside the
    -- tolerance.
    local waypoint = action.path[action.path_index]
    local is_last = not action.path[action.path_index + 1]
    local skip = is_last and 0.2 or 0.4
    if waypoint and distance(a.position, waypoint.position) < skip then
      action.path_index = action.path_index + 1
    end
    local pos = move_waypoint(action)
    if not pos then return end
    local progress = action.progress
    local d = distance(a.position, pos)
    if not progress or progress.waypoint_index ~= action.path_index then
      progress = {phase="walking", waypoint_index=action.path_index, last_progress_tick=game.tick}
      action.progress, action.progress_best = progress, d
    elseif not action.progress_best or d < action.progress_best - 0.1 then
      action.progress_best = d
      progress.last_progress_tick = game.tick
      progress.phase = "walking"
    elseif game.tick - progress.last_progress_tick >= 180 then
      progress.phase = "stalled"
    end
    -- math.atan takes one argument in LuaJIT, so use atan2(dy, dx) with
    -- dy = -dy_screen (north is negative y). atan2 runs counter-clockwise
    -- from east; Factorio directions run clockwise from north, 22.5 degrees
    -- each, so convert via pi/2 - angle.
    local angle = math.atan2(a.position.y - pos.y, pos.x - a.position.x)
    local direction = (math.floor((math.pi / 2 - angle) / (math.pi / 8) + 0.5) % 16 + 16) % 16
    a.walking_state = {walking = true, direction = direction}
  elseif action.type == "mine" then
    if not action.target.valid or a.get_main_inventory().get_item_count() >= action.start_count + action.count then
      stop(s, "succeeded") return
    end
    if action.require_marked and not action.target.to_be_deconstructed() then
      stop(s, "cancelled", "Deconstruction mark cancelled during mining") return
    end
    if not a.can_reach_entity(action.target) then stop(s, "failed", "Target moved out of reach") return end
    a.selected = action.target
    a.mining_state = {mining = true, position = action.target.position}
  elseif action.type == "craft" then
    if not a.crafting_queue or #a.crafting_queue == 0 then stop(s, "succeeded") end
  elseif action.type == "shoot" then
    a.shooting_state = {state = defines.shooting.shooting_enemies, position = action.goal}
  end
end

return {
  entity_died = entity_died,
  initialize = initialize,
  path_finished = path_finished,
  tick = tick,
  is_alive = is_alive,
  alive = alive,
  nameplate = nameplate,
  apply_nameplate = apply_nameplate,
  refresh_chart_tag = refresh_chart_tag,
  path_collision_mask = path_collision_mask,
  move_waypoint = move_waypoint,
  move_progress = move_progress,
  stop = stop,
  spawn = spawn,
  schedule_respawn = schedule_respawn,
  distance = distance,
  same_position = same_position,
  positive_integer = positive_integer,
  map_position = map_position,
  target_at_position = target_at_position,
  target = target,
  begin = begin,
  stand_candidate = stand_candidate,
  in_build_reach = in_build_reach,
  requested_surface_matches = requested_surface_matches,
  check_placement = check_placement,
  placement_errors = placement_errors,
  inventory = inventory,
  transfer_target = transfer_target,
  transfer_target_errors = transfer_target_errors,
  MAX_NAME_LENGTH = MAX_NAME_LENGTH,
  UINT32_MAX = UINT32_MAX,
}
