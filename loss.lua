local M = {}
local quality_times = {normal=1, uncommon=1.15, rare=1.30, epic=1.50, legendary=2}
function M.quality_multiplier(quality)
  if not quality then return 1 end
  if quality_times[quality.name] then return quality_times[quality.name] end
  local level = math.max(0, quality.level or 0)
  if level <= 2 then return 1 + .15 * level end
  if level <= 3 then return 1.30 + .20 * (level-2) end
  return 1.50 + .25 * (level-3)
end
function M.rate(entity,minutes,own_device)
  local multiplier=own_device and M.quality_multiplier(entity.quality) or 1
  return entity.electric_buffer_size/(minutes*60*multiplier)
end
function M.apply(r, tick, minutes, enabled, own_device, known_energy)
  local dt = math.max(0, tick - (r.loss_tick or tick))
  local e = r.entity
  local lost = 0
  local energy = enabled and dt > 0 and (known_energy or e.energy) or 0
  if energy > 0 then
    lost = math.min(energy, M.rate(e,minutes,own_device)*dt/60)
    e.energy = energy - lost
  end
  r.loss_tick = tick
  return lost
end
return M
