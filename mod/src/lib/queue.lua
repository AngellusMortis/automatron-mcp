-- Message queue: the mod pushes events here, the MCP heartbeat drains
-- them with `poll` and removes each with `ack`. `poll` never clears:
-- clearing happens only via `ack`, so a crash between poll and ack
-- re-delivers the message next cycle (at-least-once).

local MAX_ENTRIES = 512

local function ensure(s)
  s.queue = s.queue or {}
  s.queue_counter = s.queue_counter or 0
  return s.queue
end

---@param s AutomatronState
---@param type string
---@param payload table<string, any>
local function enqueue(s, type, payload)
  local queue = ensure(s)
  s.queue_counter = s.queue_counter + 1
  queue[#queue + 1] = {id = game.tick .. "-" .. s.queue_counter, type = type, payload = payload}
  if #queue > MAX_ENTRIES then
    table.remove(queue, 1)
  end
end

---@param s AutomatronState
---@return table[] queue
local function messages(s)
  return ensure(s)
end

---@param s AutomatronState
---@param id string
local function ack(s, id)
  local queue = ensure(s)
  -- Remove everything up to and including the given id: a batch ack
  -- covers every message the heartbeat drained before it.
  for i, message in ipairs(queue) do
    if message.id == id then
      for j = i, 1, -1 do table.remove(queue, j) end
      return
    end
  end
end

return {
  enqueue = enqueue,
  messages = messages,
  ack = ack,
}
