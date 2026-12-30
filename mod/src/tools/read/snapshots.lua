local snapshots = require("lib.snapshots")
local operations = {}

---@param s AutomatronState
---@param p OperationParams
---@return SnapshotRecord
operations.snapshot_create = function(s, p)
  return snapshots.capture(s, p.label, "manual")
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.snapshot_list = function(s, p)
  local limit = tonumber(p.limit) or 50
  local top = snapshots.MANUAL_CAP + snapshots.AUTO_CAP
  if limit < 1 or limit > top then error("limit must be between 1 and " .. top) end
  local out = {}
  for _, kind in ipairs({"manual", "auto"}) do
    for i = #snapshots.store(s)[kind], 1, -1 do
      local record = snapshots.store(s)[kind][i]
      if record then
        out[#out + 1] = {id = record.id, label = record.label, kind = record.kind, tick = record.tick}
      end
    end
  end
  table.sort(out, function(a, b) return a.id > b.id end)
  while #out > limit do table.remove(out) end
  return {snapshots = out}
end

---@param s AutomatronState
---@param p OperationParams
---@return table<string, any>
operations.snapshot_diff = function(s, p)
  assert(p.id, "id is required")
  local from = snapshots.find(s, assert(tonumber(p.id)))
  local to = p.other_id and snapshots.find(s, assert(tonumber(p.other_id))) or snapshots.capture(s, "auto", "auto")
  return snapshots.diff(from, to)
end

return {
  operations = operations,
}
