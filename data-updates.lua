local shared = require("shared")
for name, entity in pairs(data.raw.accumulator) do
  local index = shared.identify(name)
  if index and name ~= shared.tiers[index].name then
    local base = data.raw.accumulator[shared.tiers[index].name]
    entity.collision_mask = table.deepcopy(base.collision_mask)
  end
end
