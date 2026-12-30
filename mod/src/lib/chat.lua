local MAX_LEN = 300
local MIN_INTERVAL_TICKS = 30

---@param text string
---@return string
local function sanitize(text)
  text = tostring(text)
  -- Fold fullwidth ASCII (3-byte UTF-8, E3/EE lead) to ASCII and drop
  -- control characters; byte-based, since Factorio is Lua 5.2.
  text = text:gsub("([\226\239][\128-\191][\128-\191])", function(seq)
    local lead = seq:byte(1)
    local cp = ((lead - 224) * 64 + (seq:byte(2) - 128)) * 64 + (seq:byte(3) - 128)
    if cp >= 0xFF01 and cp <= 0xFF5E then return string.char(cp - 0xFEE0) end
    if cp == 0x3000 then return " " end
    return seq
  end)
  text = text:gsub("[%c]", " ")
  text = text:match("^%s*(.-)%s*$") or ""
  if #text > MAX_LEN then text = text:sub(1, MAX_LEN) end
  return text
end

---@param s AutomatronState
---@param key string
---@return boolean
local function rate_limited(s, key)
  s.chat_last = s.chat_last or {}
  local last = s.chat_last[key] or -math.huge
  if game.tick - last < MIN_INTERVAL_TICKS then return true end
  s.chat_last[key] = game.tick
  return false
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function announce(s, p)
  local text = sanitize(p.text or "")
  if text == "" then error("text must not be empty") end
  if rate_limited(s, "announce") then error("announce is rate-limited") end
  game.print(text)
  return {ok = true, text = text}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function say(s, p)
  local text = sanitize(p.text or "")
  if text == "" then error("text must not be empty") end
  if rate_limited(s, "say") then error("say is rate-limited") end
  local player = p.player and game.get_player(p.player) or nil
  if p.player and not player then error("Unknown player: " .. tostring(p.player)) end
  if player then player.print(text) else game.print(text) end
  return {ok = true, text = text, player = player and player.name or nil}
end

return {
  announce = announce,
  say = say,
  sanitize = sanitize,
}
