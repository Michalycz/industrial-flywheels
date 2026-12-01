local sizes={.65,.95,1.3,1.8}
for tier=1,4 do
  local explosion=table.deepcopy(data.raw.explosion['accumulator-explosion'])
  explosion.name='ifw-rotor-burst-'..tier
  explosion.scale=sizes[tier]
  for _,effect in ipairs(explosion.created_effect.action_delivery.target_effects) do
    effect.repeat_count=math.floor(effect.repeat_count*(.45+tier*.3))
    effect.speed_from_center=effect.speed_from_center*(.7+tier*.4)
  end
  explosion.light={intensity=.6,size=4+tier*2,color={r=1,g=.5,b=.15}}
  data:extend({explosion})
end
local spark=table.deepcopy(data.raw.explosion['spark-explosion']
  or data.raw.explosion['explosion-hit'] or data.raw.explosion['accumulator-explosion'])
spark.name='ifw-rotor-spark'
spark.scale=.18
spark.sound=nil; spark.created_effect=nil; spark.explosion_effect=nil
spark.light={intensity=.3,size=1.3,color={r=1,g=.65,b=.2}}
data:extend({spark})
