local conversation = require("lib.conversation")
local operations = {}

---@param s AutomatronState
---@param p OperationParams
---@return ConversationPollResult
operations.conversation_poll = function(s, p) return conversation.poll(s, p) end

---@param s AutomatronState
---@param p OperationParams
---@return ConversationOkResult
operations.register_agent = function(s, p) return conversation.register_agent(s, p) end

---@param s AutomatronState
---@param p OperationParams
---@return ConversationClaimResult
operations.conversation_claim = function(s, p) return conversation.claim(s, p) end

---@param s AutomatronState
---@param p OperationParams
---@return ConversationOkResult
operations.conversation_release = function(s, p) return conversation.release(s, p) end

---@param s AutomatronState
---@param p OperationParams
---@return ConversationOkResult
operations.conversation_reply = function(s, p) return conversation.reply(s, p) end

---@param s AutomatronState
---@param p OperationParams
---@return ConversationOkResult
operations.conversation_deliver_blueprint = function(s, p)
  return conversation.deliver_blueprint(s, p)
end

return {
  operations = operations,
}
