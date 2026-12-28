-- FactorioTest mod tests: operations are the contract, invoked directly
-- through the remote interface, so no RCON and no Python. Headless mode
-- loads a lab-tile save, so only buildable tiles are available; tests set
-- up their own entities and never touch the map beyond that.
-- luassert (load_luassert = true) replaces the global assert with its
-- extended form, so assert.are.* and assert.is.* work here.

-- remote.interfaces only lists function names; calls go through
-- remote.call, which returns the function's return value.
local function invoke(operation, params)
  return remote.call("automatron-mcp", "invoke", operation, params)
end
local function get_agent()
  return remote.call("automatron-mcp", "get_agent")
end
local function dispatch(command)
  return remote.call("automatron-mcp", "dispatch", command)
end
local function ask(command)
  return remote.call("automatron-mcp", "ask", command)
end

local function agent()
  return assert(get_agent(), "agent not spawned")
end

-- Wait until predicate() holds, then run check() inside the on_tick
-- handler and complete the part. on_tick marks the part async, so the
-- test body returns immediately; assertions after this call would run
-- before any tick passes.
local function until_true(predicate, ticks, check)
  -- the part timeout is 3600 ticks by default; raise it so the wait
  -- below can actually elapse.
  async(ticks + 60)
  local elapsed = 0
  on_tick(function()
    elapsed = elapsed + 1
    -- ping refreshes the mod's heartbeat, which otherwise cancels the
    -- running action after 600 ticks of no dispatch.
    invoke("ping", {})
    if predicate() then
      if check then check() end
      done()
      return false
    end
    if elapsed >= ticks then
      -- leave no action running for the next test
      pcall(invoke, "cancel_action", {})
      error("timed out waiting " .. ticks .. " ticks")
    end
  end)
end

return {invoke = invoke, get_agent = get_agent, dispatch = dispatch, ask = ask, agent = agent, until_true = until_true}
