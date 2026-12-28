local helpers = require("test.helpers")
local invoke = helpers.invoke

-- One player asks two agents; the queue must keep them apart.
local function ask(agent_name, text)
  local conversation = require("lib.conversation")
  return conversation.submit(storage.automatron_mcp, 1, agent_name, text)
end

describe("conversation (KillM 0.1.34)", function()
  test("poll returns only the asked agent's pending messages", function()
    assert.is_true(ask("zed", "what is the phase?"))
    assert.is_true(ask("zed", "what is the phase?"))
    local polled = invoke("conversation_poll", {agent = "zed"})
    assert.is_true(#polled.messages >= 1)
    for _, message in ipairs(polled.messages) do
      assert.are.equal(message.agent, "zed")
      assert.are.equal(message.player, game.get_player(1).name)
    end
    local other = invoke("conversation_poll", {agent = "other"})
    assert.are.equal(#other.messages, 0)
  end)

  test("claim, reply and release move a message through its states", function()
    local polled = invoke("conversation_poll", {agent = "zed"})
    local id = polled.messages[1].id
    local claimed = invoke("conversation_claim", {id = id})
    assert.are.equal(claimed.agent, "zed")
    assert.is_string(claimed.text)
    assert.is_table(claimed.history)
    assert.is_table(claimed.context)
    local released = invoke("conversation_release", {id = id})
    assert.is_true(released.ok)
    local reclaimed = invoke("conversation_claim", {id = id})
    assert.are.equal(reclaimed.id, id)
    local replied = invoke("conversation_reply", {id = id, text = "phase 0"})
    assert.is_true(replied.ok)
  end)
end)
