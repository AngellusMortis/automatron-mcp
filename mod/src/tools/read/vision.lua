local vision_lib = require("lib.vision")
local operations = {}

---@param s AutomatronState
---@param p OperationParams
---@return VisionResult
operations.vision = function(s, p)
  return vision_lib.vision(s, p)
end

return {
  operations = operations,
}
