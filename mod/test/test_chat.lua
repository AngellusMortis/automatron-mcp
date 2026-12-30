local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("chat", function()
  after_each(function()
    storage.automatron_mcp.chat_last = {}
  end)
  test("announce prints and returns the text", function()
    local result = invoke("chat_announce", {text = "hello"})
    assert.is_true(result.ok)
    assert.are.equal(result.text, "hello")
  end)

  test("say without a player broadcasts", function()
    local result = invoke("chat_say", {text = "hi"})
    assert.is_true(result.ok)
    assert.are.equal(result.text, "hi")
    assert.is_nil(result.player)
  end)

  test("say sanitizes control characters and caps length", function()
    local result = invoke("chat_announce", {text = "a\nb" .. string.rep("x", 400)})
    assert.is_true(result.ok)
    assert.are.equal(#result.text, 300)
    assert.are.equal(result.text:sub(1, 3), "a b")
  end)

  test("say rate-limits rapid repeats", function()
    assert.is_true(invoke("chat_say", {text = "one"}).ok)
    assert.is_false(pcall(invoke, "chat_say", {text = "two"}))
  end)

  test("chat off makes announce a no-op", function()
    settings.global["automatron-mcp-chat-enabled"] = {value = false}
    assert.is_false(invoke("chat_announce", {text = "hello"}).ok)
    settings.global["automatron-mcp-chat-enabled"] = {value = true}
  end)
end)
