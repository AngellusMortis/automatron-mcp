-- adapted from Factorio MCP Server 1.0.3 (chengjiang, GPLv3) — idea only, no code copied
local metrics = require("lib.metrics")
local control = require("lib.control")

---@class HealthCheck
---@field name string
---@field passed boolean
---@field detail string?

---@class HealthResult
---@field passed integer
---@field failed integer
---@field total integer
---@field factorio_version string
---@field checks HealthCheck[]

---@param name string
---@param fn fun(): boolean
---@return HealthCheck
local function check(name, fn)
  local ok, passed = pcall(fn)
  if ok and passed then return {name = name, passed = true} end
  return {name = name, passed = false, detail = ok and "check returned false" or tostring(passed)}
end

---@param s AutomatronState
---@param operations table<string, fun(...): any>
---@return HealthResult
local function run(s, operations)
  local checks = {}
  checks[#checks + 1] = check("json round-trip", function()
    local encoded = helpers.table_to_json({a = 1, b = "x", list = {1, 2}})
    local decoded = helpers.json_to_table(encoded)
    return decoded ~= nil and decoded.a == 1 and decoded.b == "x" and decoded.list[1] == 1 and decoded.list[2] == 2
  end)
  checks[#checks + 1] = check("operations registry: ping", function()
    return type(operations.ping) == "function"
  end)
  checks[#checks + 1] = check("operations registry: help", function()
    return type(operations.help) == "function"
  end)
  checks[#checks + 1] = check("operations registry: every entry callable", function()
    for _, handler in pairs(operations) do
      if type(handler) ~= "function" then return false end
    end
    return true
  end)
  checks[#checks + 1] = check("server_status returns a table", function()
    return type(metrics.get_server_status()) == "table"
  end)
  checks[#checks + 1] = check("performance_metrics returns a table", function()
    return type(metrics.get_performance_metrics(s)) == "table"
  end)
  checks[#checks + 1] = check("memory_metrics returns a table", function()
    return type(metrics.get_memory_metrics()) == "table"
  end)
  checks[#checks + 1] = check("entity_metrics returns a table", function()
    return type(metrics.get_entity_metrics()) == "table"
  end)
  checks[#checks + 1] = check("control.set_game_speed clamps", function()
    local previous = game.speed
    local result = control.set_game_speed({speed = 2000})
    game.speed = previous
    return result.speed == 1000
  end)
  local passed = 0
  for _, entry in ipairs(checks) do if entry.passed then passed = passed + 1 end end
  return {passed = passed, failed = #checks - passed, total = #checks,
    factorio_version = script.active_mods.base, checks = checks}
end

return {
  run = run,
}
