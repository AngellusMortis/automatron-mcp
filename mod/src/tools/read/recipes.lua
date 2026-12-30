local recipes = require("lib.recipes")
local operations = {}

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.find_recipes = function(s, p)
  return recipes.find_recipes(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.recipe_machines = function(s, p)
  return recipes.recipe_machines(s, p)
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.recipe_details = function(s, p)
  return recipes.recipe_details(s, p)
end

return {
  operations = operations,
}
