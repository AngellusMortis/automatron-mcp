-- mod_gui.get_button_flow nests the button flow inside two frames, so
-- destroying the last button leaves an empty frame behind (a small box
-- at the top of the screen). Drop the empty inner frame and, once it is
-- the outer frame's last child, the outer frame too.
local mod_gui = require("__core__/lualib/mod-gui")

---@param player LuaPlayer?
---@param name string
local function remove(player, name)
  if not (player and player.valid and player.connected) then return end
  local flow = mod_gui.get_button_flow(player)
  if not flow then return end
  local button = flow[name]
  if button and button.valid then button.destroy() end
  if #flow.children_names == 0 then
    local outer = flow.parent
    flow.destroy()
    if outer and outer.valid and #outer.children_names == 0 then outer.destroy() end
  end
end

return {remove = remove}
