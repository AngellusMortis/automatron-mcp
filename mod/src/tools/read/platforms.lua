local platforms = require("lib.platforms")
local operations = {}

---@return table<string, any>
operations.list_platforms = function()
  return platforms.list_platforms()
end

return {
  operations = operations,
}
