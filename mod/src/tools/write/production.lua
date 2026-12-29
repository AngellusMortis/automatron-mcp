local scopes = require("lib.scopes")
local operations = {}

local function disabled()
  if not scopes.enabled("write") then error("write scope is disabled") end
end

---@class ResearchResult
---@field current string?
---@field progress number
---@field available string[]

---@param s AutomatronState
---@param p OperationParams
---@return ResearchResult
operations.research = function(s, p)
  disabled()
  local force = game.forces[p.force or (s.agent and s.agent.force.name) or "player"]
  if p.start then assert(force.add_research(p.start), "Research could not be queued") end
  local available = {}
  for name, tech in pairs(force.technologies) do
    if tech.enabled and not tech.researched then
      local ready = true
      for _, prereq in pairs(tech.prerequisites) do if not prereq.researched then ready = false end end
      if ready then available[#available + 1] = name end
    end
  end
  table.sort(available)
  return {current = force.current_research and force.current_research.name or nil,
          progress = force.research_progress, available = available}
end

return {
  operations = operations,
}
