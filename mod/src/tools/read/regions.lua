local regions = require("lib.regions")
local operations = {}

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.register_region = function(s, p)
  return regions.register_region(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.world_memory = function(s, p)
  return regions.world_memory(s, p)
end

---@param s AutomatronState
---@param _p OperationParams
---@return table<string, any>
operations.world_overview = function(s, _p)
  return regions.world_overview(s)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.region_scan = function(s, p)
  return regions.region_scan(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.events_since = function(s, p)
  return regions.events_since(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.trace_shortage = function(s, p)
  return regions.trace_shortage(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.compile_production_line = function(s, p)
  return regions.compile_production_line(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.regional_route = function(s, p)
  return regions.regional_route(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.simulate_line = function(s, p)
  return regions.simulate_line(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.prepare_validated_line = function(s, p)
  return regions.prepare_validated_line(s, p)
end

return {
  operations = operations,
}
