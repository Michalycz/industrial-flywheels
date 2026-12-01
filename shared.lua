local M = {frame_count = 32, sprite_size = 640, sprite_scale = 0.25,
  fast_tick = 2, fast_slots = 5, regular_tick = 10, loss_slots = 30, max_banks = 64, capacitor_name = "ifw-capacitor-block",
  schema = 22, build = "settings-native-r24"}
M.mode_colors={capacity={r=.12,g=1,b=.58},balanced={r=.20,g=.58,b=1},speed={r=1,g=.46,b=.10}}
M.tiers = {
  {name="ifw-flywheel-1", capacity="50MJ", power="4MW", capacity_j=50e6, power_w=4e6, health=350, rotations_per_second=.45, weight=200, radius=2, loss_minutes=4},
  {name="ifw-flywheel-2", capacity="250MJ", power="20MW", capacity_j=250e6, power_w=20e6, health=650, rotations_per_second=.65, weight=300, radius=4, loss_minutes=6},
  {name="ifw-flywheel-3", capacity="1500MJ", power="100MW", capacity_j=1500e6, power_w=100e6, health=1000, rotations_per_second=.90, weight=500, radius=5, loss_minutes=10},
  {name="ifw-flywheel-4", capacity="3000MJ", power="150MW", capacity_j=3000e6, power_w=150e6, health=1300, rotations_per_second=1.05, weight=700, radius=5, loss_minutes=20}
}
function M.default_mode(index) return index == 4 and "capacity" or "standard" end
function M.parameters(index, mode, banks)
  local tier = M.tiers[index]
  local capacity, output = tier.capacity_j, tier.power_w
  if index == 4 then
    if mode == "speed" then capacity, output = capacity / 3, output * 5
    elseif mode == "balanced" then capacity, output = 5e9, 150e6
    else capacity, output = capacity * 5, output / 10 end
  end
  return capacity + tier.capacity_j * .25 * banks, output * .5 ^ banks, tier.power_w
end
function M.variant_name(index, mode, banks)
  if banks == 0 and mode == M.default_mode(index) then return M.tiers[index].name end
  return M.tiers[index].name .. "-" .. mode .. "-b" .. banks
end
function M.identify(name)
  local index, tail = name:match("^ifw%-flywheel%-(%d)(.*)$")
  index = tonumber(index)
  if not index or not M.tiers[index] then return nil end
  if tail == "" then return index, M.default_mode(index), 0 end
  local mode, banks = tail:match("^%-(%a+)%-b(%d+)$")
  banks = tonumber(banks)
  if not banks or banks > M.max_banks then return nil end
  if (index == 4 and (mode == "capacity" or mode == "balanced" or mode == "speed")) or (index < 4 and mode == "standard") then
    return index, mode, banks
  end
end
return M
