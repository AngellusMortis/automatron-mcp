local chat = require("lib.chat")
local scopes = require("lib.scopes")
local operations = {}

operations.chat_announce = function(s, p)
  if not scopes.enabled("chat") then return {ok = false} end
  return chat.announce(s, p or {})
end

operations.chat_say = function(s, p)
  if not scopes.enabled("chat") then return {ok = false} end
  return chat.say(s, p or {})
end

return {
  operations = operations,
}
