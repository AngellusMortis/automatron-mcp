local world = require("lib.world")
local scopes = require("lib.scopes")
local operations = {}

---@class TrainRecord
---@field id integer
---@field state integer
---@field manual_mode boolean
---@field speed number
---@field schedule TrainScheduleRead?
---@field group string
---@field station string?
---@field carriages WorldEntity[]

---@class TrainScheduleRead
---@field current integer
---@field records ScheduleRecordRead[]?

---@class ScheduleRecordRead
---@field station string?
---@field rail integer?
---@field rail_direction integer?
---@field wait_conditions WaitConditionRead[]?
---@field temporary boolean?
---@field created_by_interrupt boolean?
---@field allows_unloading boolean?

---@class WaitConditionRead
---@field type string
---@field compare_type string?
---@field ticks integer?

---@class TrainsResult
---@field trains TrainRecord[]

---@param s AutomatronState
---@param p OperationParams
---@return TrainsResult
operations.trains = function(s, p)
  if not scopes.enabled("write") then return {trains = {}} end
  local modifying = p.manual_mode ~= nil or p.schedule ~= nil or p.go_to_station ~= nil
  if modifying and p.train_id == nil then
    error("An explicit train_id is required when modifying a train")
  end
  local filter = {}
  if p.train_id ~= nil then filter.id = p.train_id end
  if p.surface ~= nil then filter.surface = p.surface end
  local trains = game.train_manager.get_trains(filter)
  for _, train in ipairs(trains) do
    if train.valid then
      if p.manual_mode ~= nil then train.manual_mode = p.manual_mode end
      if p.schedule ~= nil then
        ---@diagnostic disable-next-line: assign-type-mismatch
        train.schedule = p.schedule
      end
      if p.go_to_station ~= nil then train.go_to_station(p.go_to_station) end
    end
  end
  local result = {}
  for _, train in ipairs(trains) do
    if train.valid then
      local carriages = {}
      for _, carriage in ipairs(train.carriages) do
        carriages[#carriages + 1] = world.entity(carriage, false, s)
      end
      local schedule = nil
      if train.schedule then
        schedule = {current = train.schedule.current, records = {}}
        ---@diagnostic disable-next-line: undefined-field -- train.schedule is a LuaSchedule at runtime
        for _, record in ipairs(train.schedule:get_records()) do
          schedule.records[#schedule.records + 1] = {
            station = record.station, rail = record.rail and record.rail.unit_number or nil,
            rail_direction = record.rail_direction, wait_conditions = record.wait_conditions,
            temporary = record.temporary, created_by_interrupt = record.created_by_interrupt,
            allows_unloading = record.allows_unloading}
        end
      end
      result[#result + 1] = {id = train.id, state = train.state, manual_mode = train.manual_mode,
        speed = train.speed, schedule = schedule, group = train.group,
        station = train.station and train.station.backer_name or nil, carriages = carriages}
    end
  end
  return {trains = result}
end

return {
  operations = operations,
}
