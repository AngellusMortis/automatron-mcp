local helpers = require("test.helpers")
local invoke = helpers.invoke

local function clear_queue()
  -- Loop: acking never enqueues, but the setting restores below do,
  -- so drain until poll reports an empty queue.
  while true do
    local messages = invoke("poll", {}).messages
    if #messages == 0 then return end
    for _, message in ipairs(messages) do
      invoke("ack", {id = message.id})
    end
  end
end

describe("message queue", function()
  before_each(function()
    clear_queue()
  end)
  after_each(function()
    settings.global["automatron-mcp-admin-enabled"] = {value = true}
    settings.global["automatron-mcp-player-enabled"] = {value = true}
    settings.global["automatron-mcp-write-enabled"] = {value = true}
    settings.global["automatron-mcp-conversation-enabled"] = {value = true}
    clear_queue()
  end)

  test("poll returns the ping fields plus an empty queue first", function()
    local result = invoke("poll", {})
    assert.is_string(result.version)
    assert.is_string(result.factorio_version)
    assert.are.equal(result.connected_players, 1)
    assert.is_table(result.messages)
    assert.are.equal(#result.messages, 0)
  end)

  test("poll does not clear the queue", function()
    invoke("set_scope_enabled", {scope = "admin", enabled = false})
    assert.are.equal(#invoke("poll", {}).messages, 1)
    assert.are.equal(#invoke("poll", {}).messages, 1)
  end)

  test("ack removes one entry by id", function()
    invoke("set_scope_enabled", {scope = "admin", enabled = false})
    local message = invoke("poll", {}).messages[1]
    assert.is_string(message.id)
    assert.are.equal(message.type, "scopes_changed")
    assert.are.equal(message.payload.scope, "admin")
    assert.is_false(message.payload.enabled)
    assert.is_true(invoke("ack", {id = message.id}).ok)
    assert.are.equal(#invoke("poll", {}).messages, 0)
  end)

  test("ack of an unknown id is a no-op", function()
    invoke("set_scope_enabled", {scope = "admin", enabled = false})
    assert.is_true(invoke("ack", {id = "no-such-id"}).ok)
    assert.are.equal(#invoke("poll", {}).messages, 1)
  end)

  test("set_scope_enabled enqueues one message per change", function()
    invoke("set_scope_enabled", {scope = "admin", enabled = false})
    invoke("set_scope_enabled", {scope = "player", enabled = false})
    local messages = invoke("poll", {}).messages
    assert.are.equal(#messages, 2)
    assert.are_not.equal(messages[1].id, messages[2].id)
    assert.are.equal(messages[1].payload.scope, "admin")
    assert.are.equal(messages[2].payload.scope, "player")
  end)

  test("a GUI setting change enqueues a message", function()
    settings.global["automatron-mcp-write-enabled"] = {value = false}
    local messages = invoke("poll", {}).messages
    assert.are.equal(#messages, 1)
    assert.are.equal(messages[1].type, "scopes_changed")
    assert.are.equal(messages[1].payload.scope, "write")
    assert.is_false(messages[1].payload.enabled)
  end)
end)
