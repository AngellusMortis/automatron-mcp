-- Operation-level coverage for the mod tests.
--
-- Factorio strips debug.sethook from its LuaJIT, so true line coverage is
-- impossible here. Instead every exported entry point (each M.operations
-- handler plus the M.* event/tick functions) is wrapped with a counter;
-- flush() writes "file:function:hits" lines via helpers.write_file, which
-- lands in the data directory's script-output folder. The host-side
-- .bin/coverage reporter turns that into coverage.xml.
--
-- Required from control.lua only when the factorio-test mod is present,
-- before the operations registry is built, so the wrappers are the ones
-- remote.add_interface dispatches to. Production runs never load this.
local M = {}

local hits = {}
local wrapped = {}

local function wrap(file, name, fn)
  if type(fn) ~= "function" then return end
  wrapped[#wrapped + 1] = {file = file, name = name}
  hits[file .. ":" .. name] = 0
  return function(...)
    hits[file .. ":" .. name] = hits[file .. ":" .. name] + 1
    return fn(...)
  end
end

local function wrap_module(file, module)
  for name, fn in pairs(module.operations or {}) do
    module.operations[name] = wrap(file, name, fn)
  end
  for name, fn in pairs(module) do
    if name ~= "operations" then module[name] = wrap(file, name, fn) end
  end
end

function M.install(agent, world, attention, planner, blueprints, camera)
  wrap_module("lib/agent.lua", agent)
  wrap_module("lib/world.lua", world)
  wrap_module("lib/attention.lua", attention)
  wrap_module("lib/planner.lua", planner)
  wrap_module("lib/blueprints.lua", blueprints)
  wrap_module("lib/camera.lua", camera)
end

function M.flush()
  local lines = {}
  for _, entry in ipairs(wrapped) do
    lines[#lines + 1] = entry.file .. ":" .. entry.name .. ":" .. tostring(hits[entry.file .. ":" .. entry.name] or 0)
  end
  helpers.write_file("automatron-mcp-coverage.txt", table.concat(lines, "\n") .. "\n", false)
end

return M
