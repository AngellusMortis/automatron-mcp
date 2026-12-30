---@param position MapPosition
---@return string
local function gps(position)
  return string.format("[gps=%.2f, %.2f]", position.x, position.y)
end

---@param position MapPosition
---@return table<string, any>
local function with_gps(position)
  return {x = position.x, y = position.y, gps = gps(position)}
end

return {
  gps = gps,
  with_gps = with_gps,
}
