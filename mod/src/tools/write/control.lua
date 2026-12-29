local control = require("lib.control")
local operations = {}

---@param _s AutomatronState
---@return SaveGameResult
operations.save_game = function(_s) return control.save_game() end

return {
  operations = operations,
}
