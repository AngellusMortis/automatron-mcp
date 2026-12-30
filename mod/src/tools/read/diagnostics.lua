local diagnostics = require("lib.diagnostics")
local operations = {}

operations.inspect_power = function(s, p)
  return diagnostics.inspect_power(s, p or {})
end

operations.base_power_overview = function(s, p)
  return diagnostics.inspect_power(s, p or {})
end

operations.inspect_threats = function(s, p)
  return diagnostics.inspect_threats(s, p or {})
end

operations.inspect_pollution = function(s, p)
  return diagnostics.inspect_pollution(s, p or {})
end

operations.inspect_defenses = function(s, p)
  return diagnostics.inspect_defenses(s, p or {})
end

operations.base_defenses_overview = function(s, p)
  return diagnostics.inspect_defenses(s, p or {})
end

operations.logistic_networks = function(s, p)
  return diagnostics.logistic_networks(s, p or {})
end

operations.inspect_transport = function(s, p)
  return diagnostics.inspect_transport(s, p or {})
end

operations.inspect_resources = function(s, p)
  return diagnostics.inspect_resources(s, p or {})
end

operations.base_resources_overview = function(s, p)
  return diagnostics.inspect_resources(s, p or {})
end

operations.list_trains = function(s, p)
  return diagnostics.list_trains(s, p or {})
end

operations.inspect_area = function(s, p)
  return diagnostics.inspect_area(s, p or {})
end

return {
  operations = operations,
}
