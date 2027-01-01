local helpers = require("test.helpers")
local invoke, dispatch = helpers.invoke, helpers.dispatch

local function toggle(name, value)
  settings.global[name] = {value = value}
end

local function clear_queue()
  while true do
    local messages = invoke("poll", {}).messages
    if #messages == 0 then return end
    for _, message in ipairs(messages) do
      invoke("ack", {id = message.id})
    end
  end
end

local function pending_token()
  local messages = invoke("poll", {}).messages
  for _, message in ipairs(messages) do
    if message.type == "create_user_token" then return message.payload end
  end
  return nil
end

local function close_token_frame()
  local player = game.get_player(1)
  local frame = player.gui.screen.automatron_token_frame
  if frame and frame.valid then frame.destroy() end
end

describe("/automatron token", function()
  before_each(function()
    clear_queue()
  end)
  after_each(function()
    toggle("automatron-mcp-token-scopes", "admin,agent,chat,player,write")
    toggle("automatron-mcp-token-players", "")
    clear_queue()
    close_token_frame()
  end)

  test("default scopes are the allowed list plus read", function()
    dispatch({player_index = 1, parameter = "token"})
    local payload = pending_token()
    assert.is_truthy(payload)
    assert.are.equal(payload.username, game.get_player(1).name)
    assert.are.same(payload.scopes, {"admin", "agent", "chat", "player", "read", "write"})
  end)

  test("explicit scopes drop unallowed ones and add read once", function()
    dispatch({player_index = 1, parameter = "token read,player,nope"})
    local payload = pending_token()
    assert.are.same(payload.scopes, {"read", "player"})
  end)

  test("read is added even when passed twice", function()
    dispatch({player_index = 1, parameter = "token read,read"})
    local payload = pending_token()
    assert.are.same(payload.scopes, {"read"})
  end)

  test("a player off the allow-list enqueues nothing", function()
    toggle("automatron-mcp-token-players", "SomebodyElse")
    dispatch({player_index = 1, parameter = "token"})
    assert.is_nil(pending_token())
  end)

  test("a player on the allow-list enqueues", function()
    toggle("automatron-mcp-token-players", game.get_player(1).name)
    dispatch({player_index = 1, parameter = "token player"})
    local payload = pending_token()
    assert.are.same(payload.scopes, {"read", "player"})
  end)

  test("return_user_token shows the GUI to the requesting player", function()
    local ok = invoke("return_user_token", {
      username = game.get_player(1).name,
      token = "sekrit-token",
      expiration = "2026-12-29T08:00:00Z",
    })
    assert.is_true(ok.ok)
    local frame = game.get_player(1).gui.screen.automatron_token_frame
    assert.is_truthy(frame)
    assert.is_truthy(frame.valid)
    assert.are.equal(frame.automatron_token_box.text, "sekrit-token")
    assert.is_true(frame.automatron_token_box.read_only)
    assert.are.same(
      frame.automatron_token_expiration.caption,
      {"automatron-mcp.token-expiration", "2026-12-29T08:00:00Z"}
    )
  end)

  test("return_user_token is a no-op for a disconnected player", function()
    local ok = invoke("return_user_token", {
      username = "NobodyHere",
      token = "sekrit-token",
      expiration = "2026-12-29T08:00:00Z",
    })
    assert.is_true(ok.ok)
    assert.is_nil(game.get_player(1).gui.screen.automatron_token_frame)
  end)
end)
