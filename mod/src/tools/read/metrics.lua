-- adapted from Factorio MCP Server 1.0.3 (chengjiang, GPLv3) — idea only, no code copied
local metrics = require("lib.metrics")
local operations = {}

---@param _s AutomatronState
---@return ServerStatusResult
operations.server_status = function(_s) return metrics.get_server_status() end

---@param s AutomatronState
---@return PerformanceMetricsResult
operations.performance_metrics = function(s) return metrics.get_performance_metrics(s) end

---@param _s AutomatronState
---@return MemoryMetricsResult
operations.memory_metrics = function(_s) return metrics.get_memory_metrics() end

---@param _s AutomatronState
---@return EntityMetricsResult
operations.entity_metrics = function(_s) return metrics.get_entity_metrics() end

return {
  operations = operations,
}
