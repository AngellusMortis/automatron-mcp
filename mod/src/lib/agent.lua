local world = require("lib.world")
local M = {operations = {}}

local RESPAWN_DELAY = 5 * 60
local RESPAWN_RETRY = 60
local MAP_LIMIT = 1000000
local UINT32_MAX = 4294967295
local MAX_EXACT_INTEGER = 9007199254740991
local DEFAULT_NAME = "Automatron"
-- 38/255 is dark gray; the engine stores color channels as uint8, so
-- only 0-255 values survive a round trip through LuaEntity.color.
local DEFAULT_COLOR = {r = 38, g = 38, b = 38}
local MAX_NAME_LENGTH = 40
-- signal-dot is the player dot; it marks the engineer as a player-like
-- presence rather than a generic map marker.
local CHART_TAG_ICON = {type = "virtual", name = "signal-dot"}

local function nameplate(s)
  if not s.nameplate then
    s.nameplate = {name = DEFAULT_NAME, color = {r = DEFAULT_COLOR.r, g = DEFAULT_COLOR.g, b = DEFAULT_COLOR.b}}
  end
  return s.nameplate
end



local function is_alive(s)
  return s.agent and s.agent.valid and s.agent.health > 0
end

local function alive(s)
  assert(is_alive(s), "AI character is absent or dead; waiting for respawn or use respawn_agent")
  return s.agent
end

local function apply_nameplate(s)
  if is_alive(s) then
    local plate = nameplate(s)
    s.agent.name_tag = plate.name
    s.agent.color = {r = plate.color.r / 255, g = plate.color.g / 255, b = plate.color.b / 255, a = 1}
  end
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

function M.entity_died(s, event)
  if event.entity == s.agent then schedule_respawn(s) end
end

function M.initialize(s)
  if is_alive(s) then
    apply_nameplate(s)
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

M.operations.rename_agent = function(s, p)
  local name = type(p.name) == "string" and p.name:match("^%s*(.-)%s*$") or nil
  assert(name and name ~= "" and #name <= MAX_NAME_LENGTH,
    "name must be a non-empty string of at most " .. MAX_NAME_LENGTH .. " characters")
  nameplate(s).name = name
  apply_nameplate(s)
  refresh_chart_tag(s)
  return {name = name}
end

M.operations.set_agent_color = function(s, p)
  local function channel(key)
    local value = p[key]
    assert(type(value) == "number" and value >= 0 and value <= 255, key .. " must be a number between 0 and 255")
    return math.floor(value + 0.5)
  end
  local color = {r = channel("r"), g = channel("g"), b = channel("b")}
  nameplate(s).color = color
  apply_nameplate(s)
  refresh_chart_tag(s)
  return {color = color}
end

M.operations.respawn_agent = function(s)
  if is_alive(s) then
    return {respawned = false, unit_number = s.agent.unit_number,
            surface = s.agent.surface.name, position = s.agent.position}
  end
  schedule_respawn(s)
  local character, err = spawn(s)
  if not character then
    s.respawn_error, s.respawn_tick = err, game.tick + RESPAWN_RETRY
    error(err .. "; automatic retry in 60 game ticks")
  end
  return {respawned = true, unit_number = character.unit_number,
          surface = character.surface.name, position = character.position}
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
  -- or M.tick cancels the action on its first tick when no dispatch has
  -- refreshed it since the last action.
  s.heartbeat = game.tick
  s.next_action = (s.next_action or 0) + 1
  local action = {id = tostring(s.next_action), type = kind, status = "running",
                  started_tick = game.tick, deadline = game.tick + 60 * (p.timeout or 120)}
  s.action = action
  return action
end

M.operations.agent_status = function(s)
  local a = alive(s)
  return {unit_number = a.unit_number, surface = a.surface.name, position = a.position,
          name_tag = a.name_tag, color = a.color,
          health = a.health, inventory = a.get_main_inventory().get_contents(),
          crafting_queue = a.crafting_queue,
          action = s.action and {id = s.action.id, type = s.action.type, status = s.action.status} or nil,
          last_action = s.last_action and {id = s.last_action.id, type = s.last_action.type,
                          status = s.last_action.status, detail = s.last_action.detail} or nil}
end

M.operations.move_to = function(s, p)
  local a = alive(s)
  assert(p.surface == nil or p.surface == a.surface.name, "Movement cannot teleport between surfaces")
  assert(not s.action, "Another action is running; inspect or cancel it first")
  local goal = map_position({x = p.x, y = p.y}, "goal")
  local within = p.within
  if within == nil then within = 0.5 end
  assert(type(within) == "number" and within > 0 and within <= MAP_LIMIT, "within must be positive and in map bounds")
  local timeout = p.timeout
  assert(timeout == nil or (type(timeout) == "number" and timeout > 0 and timeout <= UINT32_MAX / 60),
    "timeout must be a positive bounded number of seconds")
  local path_request = a.surface.request_path{
    bounding_box = a.prototype.collision_box, collision_mask = path_collision_mask(a),
    start = a.position, goal = goal, force = a.force, radius = within,
    entity_to_ignore = a, pathfind_flags = {prefer_straight_paths = true}
  }
  local action = begin(s, "move", p)
  action.goal, action.within, action.path_request = goal, within, path_request
  return {action_id = action.id, status = action.status}
end

function M.path_finished(s, e)
  local action = s.action
  if not action or action.type ~= "move" or e.id ~= action.path_request then return end
  if e.path and #e.path > 0 then
    action.path, action.path_index = e.path, 1
    action.progress = {phase = "walking", waypoint_index = 1, last_progress_tick = game.tick}
    ---@diagnostic disable-next-line: assign-type-mismatch
    action.progress_best = is_alive(s) and distance(s.agent.position, move_waypoint(action)) or nil
  else stop(s, "failed", e.try_again_later and "Pathfinder is busy" or "No path") end
end

M.operations.mine_entity = function(s, p)
  local e, a = target(s, p)
  assert(e.force == a.force or e.force.name == "neutral", "Cannot mine another force's entity")
  local action = begin(s, "mine", p)
  action.target, action.count = e, p.count or 1
  action.start_count = a.get_main_inventory().get_item_count()
  return {action_id = action.id, status = "running"}
end

M.operations.deconstruct_entity = function(s, p)
  local e, a = target(s, p)
  assert(e.force == a.force or e.force.name == "neutral", "Cannot deconstruct another force's entity")
  assert(e.type ~= "character" and e.type ~= "unit"
    and e.type ~= "item-entity" and e.type ~= "entity-ghost" and e.type ~= "tile-ghost",
    "Target cannot be deconstructed")
  -- mark when the engine allows it; wrecks like crash-site-spaceship are
  -- minable but not deconstructable, so the mine still runs unmarked.
  -- KillM 0.1.23 by claudio_sbc.
  local ok, marked = pcall(function()
    e.order_deconstruction(a.force)
    return e.to_be_deconstructed()
  end)
  local action = begin(s, "mine", p)
  action.target, action.count = e, p.count or 1
  action.require_marked = ok and marked == true
  action.start_count = a.get_main_inventory().get_item_count()
  return {action_id = action.id, status = "running", marked_for_deconstruction = action.require_marked}
end

M.operations.craft = function(s, p)
  local a = alive(s)
  assert(not s.action, "Another action is running")
  ---@diagnostic disable-next-line: unnecessary-assert
  assert(a.force.recipes[p.recipe] and a.force.recipes[p.recipe].enabled, "Recipe is unavailable")
  local count = p.count or 1
  assert(count > 0 and count % 1 == 0, "count must be a positive integer")
  local queued = a.begin_crafting{recipe = p.recipe, count = count, quality = p.quality}
  assert(queued > 0, "Missing crafting ingredients")
  local action = begin(s, "craft", p)
  action.recipe, action.count = p.recipe, queued
  return {action_id = action.id, queued = queued}
end

M.operations.action_status = function(s, p)
  for _, action in ipairs({s.action or false, s.last_action or false}) do
    if action and (not p.action_id or action.id == p.action_id) then
      return {action_id = action.id, type = action.type, status = action.status,
              detail = action.detail, started_tick = action.started_tick,
              finished_tick = action.finished_tick,
              progress = action.type == "move" and move_progress(action) or nil}
    end
  end
  return {status = "unknown"}
end

M.operations.cancel_action = function(s)
  local a = alive(s)
  if s.action and s.action.type == "craft" then
    while a.crafting_queue and #a.crafting_queue > 0 do
      a.cancel_crafting{index = 1, count = a.crafting_queue[1].count}
    end
  end
  stop(s, "cancelled", "Cancelled by caller")
  return {status = "cancelled"}
end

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

local function check_placement(s, a, p)
  ---@diagnostic disable-next-line: unnecessary-assert
  local item = assert(prototypes.item[p.item], "Unknown item prototype")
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
  return assert(entity.get_inventory(id), "This entity has no such inventory")
end

local function transfer_target(s, a, p, allow_position_only)
  local id, name = p.unit_number, p.name
  ---@type table|nil
  local pos = nil
  if id ~= nil then assert(positive_integer(id, MAX_EXACT_INTEGER), "Invalid unit_number") end
  assert(name == nil or type(name) == "string", "name must be a prototype name")
  if p.position ~= nil then pos = map_position(p.position, "position") end
  -- Preview requires an exact selector; keep transfer's legacy position-only lookup.
  assert(id or (pos and (name or allow_position_only)), "unit_number or name/position is required")
  if not requested_surface_matches(a, p.surface) then return nil, "wrong_surface" end

  local entity
  if id then
    entity = s.entity_refs and s.entity_refs[id]
    if not entity or not entity.valid then entity = game.get_entity_by_unit_number(id) end
    -- An ID is authoritative. Hints must agree; never fall back to a new
    -- entity that now occupies the old position.
  else
    entity = target_at_position(a.surface, a, name, pos)
  end
  if not entity or not entity.valid then return nil, "target_missing" end
  if entity.surface ~= a.surface then return entity, "wrong_surface" end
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
}

M.operations.preflight_action = function(s, p)
  local a = alive(s)
  local stand
  if p.stand_position ~= nil then stand = map_position(p.stand_position, "stand_position") end
  if p.kind == "pickup" then
    local count = p.count
    if count == nil then count = 1 end
    assert(positive_integer(count, UINT32_MAX), "Invalid count")
    local entity, target_reason = transfer_target(s, a, p)
    if not entity or target_reason == "wrong_surface" then
      local same_surface = target_reason ~= "wrong_surface"
      return {can_now=false, reason=target_reason, tick=game.tick, surface=(entity or a).surface.name,
        checks={idle=not s.action, same_surface=same_surface, reach=false},
        transferable=0, partial=true, capacity_is_estimate=true,
        candidate=stand_candidate(a, stand, same_surface, false, true)}
    end
    local reachable = target_reason == "ok"
    local source = inventory(entity, p.inventory)
    local stack = {name=p.item, quality=p.quality or "normal", count=1}
    local stock = source.get_item_count(stack)
    local destination = a.get_main_inventory()
    local capacity = destination.get_insertable_count(stack)
    local insertable = capacity > 0 and destination.can_insert(stack)
    local transferable = insertable and math.min(count, stock, capacity) or 0
    local checks = {idle=not s.action, same_surface=true, reach=reachable,
                    stock=stock, capacity=capacity, insertable=insertable}
    local reason = not checks.idle and "action_running" or
      stock == 0 and "missing_item" or not insertable and "inventory_full" or
      target_reason
    -- Centre-to-centre omits the target's extent; do not use it in place of
    -- native can_reach_entity once the character is actually there.
    local estimate = stand ~= nil and distance(stand, entity.position) <= a.reach_distance
    return {can_now=reason == "ok", reason=reason, tick=game.tick, surface=entity.surface.name,
      checks=checks, transferable=transferable, partial=transferable < count,
      capacity_is_estimate=true, candidate=stand_candidate(a, stand, true, estimate, true)}
  end
  assert(p.kind == "place", "Unsupported preflight kind")
  local checks, reason, args = check_placement(s, a, p)
  return {can_now = reason == "ok", reason = reason, tick = game.tick,
          surface = a.surface.name, checks = checks,
          candidate = stand_candidate(a, stand, checks.same_surface,
            stand and in_build_reach(a, stand, args.position), false)}
end

M.operations.place_entity = function(s, p)
  local a = alive(s)
  local _, reason, args, stack = check_placement(s, a, p)
  assert(reason == "ok", placement_errors[reason])
  assert(a.remove_item(stack) == 1, "Could not reserve the construction item")
  args.raise_built = true
  local ok, entity = pcall(a.surface.create_entity, args)
  if not ok or not entity then
    a.insert(stack)
    error(ok and "Placement failed; item returned" or tostring(entity))
  end
  world.remember(s, entity)
  return {unit_number = entity.unit_number, name = entity.name, position = entity.position,
          quality = entity.quality.name}
end

M.operations.entity_inventory = function(s, p)
  local e = target(s, p)
  local inv = inventory(e, p.inventory)
  -- count_empty_stacks ignores bar limits and misleads capacity checks;
  -- count only the empty stacks before the bar (KillM 0.1.14 by claudio_sbc).
  local bar = inv.supports_bar() and inv.get_bar() or (#inv + 1)
  local last = math.min(bar - 1, #inv)
  local free = 0
  for i = 1, last do
    if not inv[i].valid_for_read then free = free + 1 end
  end
  return {contents = inv.get_contents(), slots = #inv, empty_slots = inv.count_empty_stacks(),
    bar = bar, free_slots = free}
end

M.operations.transfer_items = function(s, p)
  assert(not s.action, "Another action is running")
  local a = alive(s)
  local e, reason = transfer_target(s, a, p, true)
  assert(reason == "ok", transfer_target_errors[reason])
  local entity_inv, agent_inv = inventory(e, p.inventory), a.get_main_inventory()
  local source, destination = agent_inv, entity_inv
  if p.direction == "from_entity" then source, destination = entity_inv, agent_inv
  else assert(p.direction == "to_entity", "direction must be to_entity or from_entity") end
  assert(type(p.count) == "number" and p.count > 0 and p.count % 1 == 0, "Invalid count")
  local stack = {name = p.item, quality = p.quality or "normal", count = p.count}
  local removed = source.remove(stack)
  stack.count = removed
  local inserted = removed > 0 and destination.insert(stack) or 0
  if inserted < removed then stack.count = removed - inserted source.insert(stack) end
  return {transferred = inserted, source_count = source.get_item_count(stack),
          destination_count = destination.get_item_count(stack)}
end

M.operations.configure_entity = function(s, p)
  local e, a = target(s, p)
  assert(e.force == a.force, "Cannot configure another force's entity")
  if p.recipe then e.set_recipe(p.recipe, p.quality) end
  if p.rotate then e.rotate{reverse = p.reverse or false} end
  if p.direction then e.direction = p.direction end
  if p.station_name then assert(e.type == "train-stop", "Target is not a station") e.backer_name = p.station_name end
  if p.control_parameters then
    local control = assert(e.get_or_create_control_behavior(), "Entity has no control behavior")
    control.parameters = p.control_parameters
  end
  return {name = e.name, position = e.position, direction = e.direction}
end

M.operations.shoot_at = function(s, p)
  local action = begin(s, "shoot", p)
  action.goal = assert(p.position, "position is required")
  action.deadline = game.tick + 60 * math.min(p.seconds or 2, 30)
  return {action_id = action.id, status = "running"}
end

function M.tick(s)
  if not s.spawned and not s.respawn_tick then M.initialize(s) end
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
  -- Keep the chart tag on the engineer; 30 ticks is plenty for a marker.
  if game.tick % 30 == 0 then refresh_chart_tag(s) end
  local action = s.action
  if not action then return end
  local a = s.agent
  if game.tick - (s.heartbeat or action.started_tick) > 600 then
    if action.type == "craft" then M.operations.cancel_action(s) end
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
    -- tolerance (KillM 0.1.34 by claudio_sbc).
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

return M
