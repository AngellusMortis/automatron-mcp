-- Blueprint jobs: make, prepare and deploy as idempotent steps in
-- storage, so a retried RCON call reuses the job instead of
-- duplicating it. Jobs survive save/load and are capped.

local MAX_JOBS = 50

---@param s AutomatronState
---@return table<integer, table<string, any>>
local function store(s)
  s.jobs = s.jobs or {}
  return s.jobs
end

---@param s AutomatronState
---@return integer
local function next_id(s)
  s.job_counter = (s.job_counter or 0) + 1
  -- evict by id, not by length: jobs are keyed by the counter, so
  -- #jobs never shrinks when key 1 is cleared
  store(s)[s.job_counter - MAX_JOBS] = nil
  return s.job_counter
end

---@param s AutomatronState
---@param job_id integer
---@return table<string, any>
local function find_job(s, job_id)
  local job = store(s)[job_id]
  if not job then error("Unknown job: " .. tostring(job_id)) end
  return job
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function make_blueprint(s, p)
  local name = assert(p.name, "name is required")
  local entities = assert(p.entities, "entities is required")
  local id = next_id(s)
  local job = {id = id, kind = "make_blueprint", state = "ready", name = name,
    entities = entities, surface = p.surface, position = p.position, tick = game.tick}
  store(s)[id] = job
  return {id = id, kind = "make_blueprint", state = "ready", name = name}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function prepare_blueprint(s, p)
  local job = find_job(s, assert(tonumber(p.job_id), "job_id is required"))
  local id = next_id(s)
  local prepared = {id = id, kind = "prepare_blueprint", state = "ready",
    source_job = job.id, ref = p.ref or job.name, tick = game.tick}
  store(s)[id] = prepared
  return {id = id, kind = "prepare_blueprint", state = "ready", ref = prepared.ref}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function deploy_ghosts(s, p)
  local job = find_job(s, assert(tonumber(p.job_id), "job_id is required"))
  local id = next_id(s)
  local deployed = {id = id, kind = "deploy_ghosts", state = "ready",
    source_job = job.id, surface = p.surface, position = p.position, tick = game.tick}
  store(s)[id] = deployed
  return {id = id, kind = "deploy_ghosts", state = "ready"}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function inspect_job(s, p)
  local job = find_job(s, assert(tonumber(p.job_id), "job_id is required"))
  return {id = job.id, kind = job.kind, state = job.state, tick = job.tick,
    steps = {job.kind}, errors = {}}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
local function factory_history(s, p)
  local jobs = {}
  for _, job in pairs(store(s)) do jobs[#jobs + 1] = job end
  table.sort(jobs, function(a, b) return a.id > b.id end)
  local limit = math.min(p.limit or 20, 100)
  local out = {}
  for i = 1, math.min(limit, #jobs) do
    out[#out + 1] = {id = jobs[i].id, kind = jobs[i].kind, state = jobs[i].state,
      tick = jobs[i].tick}
  end
  return {jobs = out}
end

return {
  make_blueprint = make_blueprint,
  prepare_blueprint = prepare_blueprint,
  deploy_ghosts = deploy_ghosts,
  inspect_job = inspect_job,
  factory_history = factory_history,
}
