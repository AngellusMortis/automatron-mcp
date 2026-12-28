local agent = require("lib.agent")
local M = {operations = {}}

M.operations.agent_status = function(s)
  local a = agent.alive(s)
  return {unit_number = a.unit_number, surface = a.surface.name, position = a.position,
          name_tag = a.name_tag, color = a.color,
          health = a.health, inventory = a.get_main_inventory().get_contents(),
          crafting_queue = a.crafting_queue,
          action = s.action and {id = s.action.id, type = s.action.type, status = s.action.status} or nil,
          last_action = s.last_action and {id = s.last_action.id, type = s.last_action.type,
                          status = s.last_action.status, detail = s.last_action.detail} or nil}
end

M.operations.respawn_agent = function(s)
  if agent.is_alive(s) then
    return {respawned = false, unit_number = s.agent.unit_number,
            surface = s.agent.surface.name, position = s.agent.position}
  end
  agent.schedule_respawn(s)
  local character, err = agent.spawn(s)
  if not character then
    s.respawn_error, s.respawn_tick = err, game.tick + 60
    error(err .. "; automatic retry in 60 game ticks")
  end
  return {respawned = true, unit_number = character.unit_number,
          surface = character.surface.name, position = character.position}
end

M.operations.rename_agent = function(s, p)
  local name = type(p.name) == "string" and p.name:match("^%s*(.-)%s*$") or nil
  assert(name and name ~= "" and #name <= agent.MAX_NAME_LENGTH,
    "name must be a non-empty string of at most " .. agent.MAX_NAME_LENGTH .. " characters")
  agent.nameplate(s).name = name
  agent.apply_nameplate(s)
  agent.refresh_chart_tag(s)
  return {name = name}
end

M.operations.set_agent_color = function(s, p)
  local function channel(key)
    local value = p[key]
    assert(type(value) == "number" and value >= 0 and value <= 255, key .. " must be a number between 0 and 255")
    return math.floor(value + 0.5)
  end
  local color = {r = channel("r"), g = channel("g"), b = channel("b")}
  agent.nameplate(s).color = color
  agent.apply_nameplate(s)
  agent.refresh_chart_tag(s)
  return {color = color}
end

return M
