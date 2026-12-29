-- chat context: the claim snapshot names the requester and nearby structures
local attention = require("tools.read.attention")
local scopes = require("lib.scopes")
local locale = require("lib.locale")

local MAX_QUESTION = 500 -- bytes
local MAX_REPLY = 6000 -- bytes
local MIN_INTERVAL = 120 -- ticks between messages of one player
local MAX_PENDING = 5
local MAX_HISTORY = 30
local EXPIRY = 36000 -- 10 min
local OFFLINE_AFTER = 600 -- 10 s without an executor poll

---@class ConversationStore
---@field messages ConversationMessageRecord[]
---@field next_id integer
---@field last_sent table<integer, integer>
---@field last_seen table<string, integer>
---@field llm_ok table<string, boolean>
---@field agent_players table<string, string[]>? -- agent -> allowed usernames (pushed by conversation_poll)
---@field scroll_at integer?
---@field shown string?

---@class ConversationMessageRecord
---@field id integer
---@field player_index integer
---@field player string
---@field agent string
---@field tick integer
---@field text string
---@field state string
---@field reply string?
---@field blueprint_delivered boolean?

---@param s AutomatronState
---@return ConversationStore
local function get_store(s)
  ---@type ConversationStore
  s.conversation = s.conversation or {messages = {}, next_id = 1, last_sent = {},
    last_seen = {}, llm_ok = {}}
  return s.conversation
end

local function is_pending(message)
  return message.state == "received" or message.state == "thinking"
end

---@param conv ConversationStore
---@param agent string
---@return boolean
local function is_offline_public(conv, agent)
  return not conv.last_seen[agent] or game.tick - conv.last_seen[agent] > OFFLINE_AFTER
    or conv.llm_ok[agent] == false
end

local function is_offline(conv, agent)
  return not conv.last_seen[agent] or game.tick - conv.last_seen[agent] > OFFLINE_AFTER
    or conv.llm_ok[agent] == false
end

local function find(conv, id)
  for _, message in ipairs(conv.messages) do
    if message.id == id then return message end
  end
end

local function expire(conv)
  for _, message in ipairs(conv.messages) do
    if is_pending(message) and game.tick - message.tick > EXPIRY then message.state = "expired" end
  end
end

--- Queue a message from a player. Anyone may ask; no admin check.
---@param s AutomatronState
---@param player_index integer
---@param agent string
---@param text string?
---@return boolean
local function submit(s, player_index, agent, text)
  if not scopes.enabled("agent") then
    local player = game.get_player(player_index)
    if player and player.valid then player.print(locale.t("conversation-disabled")) end
    return false
  end
  local player = game.get_player(player_index)
  if not (player and player.valid) then return false end
  text = (text or ""):match("^%s*(.-)%s*$") or ""
  local conv = get_store(s)
  expire(conv)
  local waiting = 0
  for _, message in ipairs(conv.messages) do
    if is_pending(message) then waiting = waiting + 1 end
  end
  local refusal
  if text == "" then
    refusal = locale.t("conversation-write-message")
  elseif #text > MAX_QUESTION then
    refusal = locale.t("conversation-too-long", MAX_QUESTION)
  elseif conv.last_sent[player_index] and game.tick - conv.last_sent[player_index] < MIN_INTERVAL then
    refusal = locale.t("conversation-wait")
  elseif waiting >= MAX_PENDING then
    refusal = locale.t("conversation-queue-full")
  end
  if refusal then
    -- Concatenating a LocalisedString table stringifies it as
    -- "Unknown key: ...", so the prefix is a locale key instead.
    player.print(locale.t("conversation-refusal", agent, refusal))
    return false
  end
  conv.last_sent[player_index] = game.tick
  ---@type ConversationMessageRecord
  local message = {
    id = conv.next_id, player_index = player_index, player = player.name,
    agent = agent, tick = game.tick, text = text, state = "received",
  }
  conv.messages[#conv.messages + 1] = message
  conv.next_id = conv.next_id + 1
  while #conv.messages > MAX_HISTORY do table.remove(conv.messages, 1) end
  player.print(locale.t("conversation-prefix", agent,
    is_offline(conv, agent) and locale.t("conversation-offline-kept") or locale.t("conversation-received")))
  return true
end

---@param conv ConversationStore
---@param p OperationParams
---@param expected string?
---@return ConversationMessageRecord
local function require_message(conv, p, expected)
  local message = find(conv, assert(p.id, "conversation message id is required"))
  assert(message, "Unknown conversation message")
  assert(expected == nil and is_pending(message) or message.state == expected,
    "Conversation message is " .. message.state)
  return message
end

local function dist_sq(a, b)
  local dx, dy = a.x - b.x, a.y - b.y
  return dx * dx + dy * dy
end

local function queueable(force, limit)
  local out = {}
  for _, tech in pairs(force.technologies) do
    if tech.enabled and not tech.researched and not tech.prototype.research_trigger then
      local prereqs_ok = true
      for _, prerequisite in pairs(tech.prerequisites) do
        if not prerequisite.researched then prereqs_ok = false break end
      end
      if prereqs_ok then out[#out + 1] = tech end
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  if limit and #out > limit then
    local capped = {}
    for i = 1, limit do capped[i] = out[i] end
    out = capped
  end
  return out
end

-- Types that are not structures; the nearby scan inverts this filter out.
-- Non-structures: inverted out of the nearby scan, so only built
-- structures remain.
local NON_STRUCTURE_TYPES = {
  "character", "unit", "entity-ghost", "tile-ghost", "tree", "simple-entity",
  "corpse", "rocket-silo-rocket", "rocket-silo-rocket-in-silo", "turret",
  "unit-spawner", "decal", "ammo-turret", "fire", "fish", "resource", "beam",
  "sticker", "spider-vehicle", "car", "locomotive", "rail-plug", "cliff",
  "item-entity", "item-on-belt", "item-request-proxy", "item-request-train",
  "item-request-ghost", "item-request-container", "item-request-item-entity",
  "item-request-item-on-belt", "item-request-item-request-proxy",
  "item-request-item-request-train", "item-request-item-request-container",
  "item-request-item-request-ghost", "item-request-item-request-item-entity",
  "item-request-item-request-item-on-belt",
}

---@param s AutomatronState
---@param requester LuaPlayer?
---@return ConversationSnapshot
local function snapshot(s, requester)
  ---@type ConversationSnapshot
  local out = {tick = game.tick, connected_players = #game.connected_players,
    ghosts_near_players = {count = 0, sample = {}}, nearby = {}, research_available = {}}
  local agent_entity = s.agent
  if agent_entity and agent_entity.valid then
    local inventory = agent_entity.get_main_inventory()
    ---@type ConversationEngineer
    local engineer = {
      position = agent_entity.position, surface = agent_entity.surface.name,
      health = agent_entity.health or 0,
      inventory = inventory and inventory.get_contents() or nil,
      action = s.action and {type = s.action.type, status = s.action.status} or nil,
    }
    out.engineer = engineer
  end
  local ok, scan = pcall(attention.scan, s, {limit = 10})
  if ok then out.base = scan end
  local ghosts, count = {}, 0
  local anchors = {}
  if requester and requester.valid then
    anchors[#anchors + 1] = requester
  end
  for _, player in pairs(game.connected_players) do
    if player and player.valid and player.surface then
      local duplicate = false
      for _, anchor in ipairs(anchors) do
        if anchor == player then duplicate = true break end
      end
      if not duplicate then anchors[#anchors + 1] = player end
    end
  end
  local origin = anchors[1] and anchors[1].position or {x = 0, y = 0}
  for _, player in ipairs(anchors) do
    if player and player.valid and player.surface then
      local found = player.surface.find_entities_filtered{
        position = player.position, radius = 120,
        type = {"entity-ghost", "tile-ghost"}, limit = 25,
      }
      count = count + #found
      for _, ghost in ipairs(found) do
        ghosts[#ghosts + 1] = {
          name = ghost.type == "entity-ghost" and ghost.ghost_name
            or ghost.ghost_prototype and ghost.ghost_prototype.name or ghost.name,
          position = {x = tonumber(ghost.position.x) or 0, y = tonumber(ghost.position.y) or 0},
          surface = player.surface.name,
          dist = dist_sq(ghost.position, origin),
        }
      end
    end
  end
  table.sort(ghosts, function(a, b) return a.dist < b.dist end)
  for _, ghost in ipairs(ghosts) do ghost.dist = nil end
  out.ghosts_near_players = {count = count, sample = {table.unpack(ghosts, 1, math.min(10, #ghosts))}}
  if requester and requester.valid and requester.surface then
    local position = requester.physical_position or requester.position
    ---@type ConversationRequester
    local requester_out = {
      position = {x = tonumber(position.x) or 0, y = tonumber(position.y) or 0},
      surface = requester.surface.name,
      force = requester.force.name or "player",
    }
    out.requester = requester_out
    local found = requester.surface.find_entities_filtered{
      position = position, radius = 32, invert = true,
      type = NON_STRUCTURE_TYPES, limit = 40,
    }
    local per_name = {}
    local entries = {}
    for _, e in ipairs(found) do
      if e.valid and e.force.name ~= "enemy" then
        per_name[e.name] = (per_name[e.name] or 0) + 1
        if per_name[e.name] <= 5 then
          entries[#entries + 1] = {
            name = e.name,
            position = {x = tonumber(e.position.x) or 0, y = tonumber(e.position.y) or 0},
            force = e.force.name,
            built_by_synthetic = s.built and e.unit_number and s.built[e.unit_number] or nil,
            dist = dist_sq(e.position, position),
          }
        end
      end
    end
    table.sort(entries, function(a, b) return a.dist < b.dist end)
    for _, entry in ipairs(entries) do entry.dist = nil end
    out.nearby = entries
    local research = {}
    for _, tech in ipairs(queueable(requester.force, 20)) do
      research[#research + 1] = tech.name
    end
    out.research_available = research
  end
  return out
end

---@class ConversationPollResult
---@field messages ConversationPollMessage[]

---@class ConversationPollMessage
---@field id integer
---@field player string
---@field agent string
---@field state string
---@field tick integer

---@param s AutomatronState
---@param p OperationParams
---@return ConversationPollResult
local function poll(s, p)
  if not scopes.enabled("agent") then return {messages = {}} end
  local conv = get_store(s)
  local agent = assert(p.agent, "agent is required")
  conv.last_seen[agent] = game.tick
  conv.llm_ok[agent] = p.llm_ok ~= false
  if type(p.registry) == "table" then conv.agent_players = p.registry end
  expire(conv)
  local messages = {}
  for _, message in ipairs(conv.messages) do
    if is_pending(message) and message.agent == agent then
      messages[#messages + 1] = {id = message.id, player = message.player,
        agent = message.agent, state = message.state, tick = message.tick}
    end
  end
  return {messages = messages}
end

---@class ConversationClaimResult
---@field id integer
---@field player string
---@field agent string
---@field text string
---@field history ConversationHistoryEntry[]
---@field context ConversationSnapshot

---@class ConversationHistoryEntry
---@field player string
---@field agent string
---@field question string
---@field reply string

---@class ConversationSnapshot
---@field tick integer
---@field connected_players integer
---@field engineer ConversationEngineer?
---@field base AttentionResult?
---@field ghosts_near_players ConversationGhostSample
---@field requester ConversationRequester?
---@field nearby ConversationNearby[]
---@field research_available string[]

---@class ConversationRequester
---@field position MapPosition
---@field surface string
---@field force string

---@class ConversationNearby
---@field name string
---@field position MapPosition
---@field force string
---@field built_by_synthetic boolean?

---@class ConversationEngineer
---@field position MapPosition
---@field surface string
---@field health number
---@field inventory (ItemWithQualityCount)[]?
---@field action ConversationAction?

---@class ConversationAction
---@field type string
---@field status string

---@class ConversationGhostSample
---@field count integer
---@field sample ConversationGhost[]

---@class ConversationGhost
---@field name string
---@field position MapPosition
---@field surface string

---@param s AutomatronState
---@param p OperationParams
---@return ConversationClaimResult
local function claim(s, p)
  if not scopes.enabled("agent") then error("agent scope is disabled") end
  local conv = get_store(s)
  local message = require_message(conv, p)
  message.state = "thinking"
  local history = {}
  for _, other in ipairs(conv.messages) do
    if other.state == "answered" and other.player_index == message.player_index
      and other.agent == message.agent then
      history[#history + 1] = {player = other.player, agent = other.agent,
        question = other.text, reply = other.reply}
    end
  end
  while #history > 6 do table.remove(history, 1) end
  return {id = message.id, player = message.player, agent = message.agent,
    text = message.text, history = history,
    context = snapshot(s, game.get_player(message.player_index))}
end

---@class ConversationOkResult
---@field ok boolean
---@field already boolean?

---@param s AutomatronState
---@param p OperationParams
---@return ConversationOkResult
local function register_agent(s, p)
  if not scopes.enabled("agent") then return {ok = true} end
  local conv = get_store(s)
  local agent = assert(p.agent, "agent is required")
  assert(type(p.players) == "table", "players is required")
  conv.agent_players = conv.agent_players or {}
  conv.agent_players[agent] = p.players
  return {ok = true}
end

---@param s AutomatronState
---@param p OperationParams
---@return ConversationOkResult
local function release(s, p)
  if not scopes.enabled("agent") then error("agent scope is disabled") end
  local conv = get_store(s)
  local message = require_message(conv, p, "thinking")
  message.state = "received"
  conv.llm_ok[message.agent] = false
  return {ok = true}
end

---@param s AutomatronState
---@param p OperationParams
---@return ConversationOkResult
local function reply(s, p)
  if not scopes.enabled("agent") then error("agent scope is disabled") end
  local conv = get_store(s)
  local message = require_message(conv, p, "thinking")
  assert(type(p.text) == "string" and p.text ~= "" and #p.text <= MAX_REPLY, "Invalid reply")
  message.state, message.reply = "answered", p.text
  local player = game.get_player(message.player_index)
  if player and player.connected then
    player.print(locale.t("conversation-prefix", message.agent,
      locale.t("conversation-reply", message.player, p.text)))
  end
  return {ok = true}
end

---@param s AutomatronState
---@param p OperationParams
---@return ConversationOkResult
local function deliver_blueprint(s, p)
  if not scopes.enabled("agent") then error("agent scope is disabled") end
  local conv = get_store(s)
  local message = require_message(conv, p, "thinking")
  if message.blueprint_delivered then return {ok = true, already = true} end
  local player = game.get_player(message.player_index)
  assert(player and player.connected, "the asking player is not connected")
  local inventory = player.get_main_inventory()
    or (player.character and player.character.get_main_inventory())
  assert(inventory, "the asking player has no inventory now (dead or in another mode)")
  local slot = inventory.find_empty_stack("blueprint")
  assert(slot, "inventory is full; free a space and ask again")
  assert(type(p.data) == "string", "blueprint missing")
  local scratch = game.create_inventory(1)
  local ok, delivered = pcall(function()
    local stack = scratch[1]
    stack.set_stack("blueprint")
    if stack.import_stack(p.data) ~= 0 or not stack.is_blueprint then return false end
    if stack.get_blueprint_entity_count() == 0 then return false end
    if type(p.label) == "string" then stack.label = p.label end
    return slot.set_stack(stack)
  end)
  scratch.destroy()
  assert(ok and delivered, "the game did not accept the generated blueprint")
  message.blueprint_delivered = true
  return {ok = true}
end

---@param s AutomatronState
local function on_nth_tick(s)
  if s.conversation then expire(s.conversation) end
end

---@param s AutomatronState
---@return ConversationStore
local function store(s) return get_store(s) end

return {
  is_offline = is_offline_public,
  submit = submit,
  poll = poll,
  register_agent = register_agent,
  claim = claim,
  release = release,
  reply = reply,
  deliver_blueprint = deliver_blueprint,
  on_nth_tick = on_nth_tick,
  store = store,
}
