local M={}
local radii={2,3,4,6}
local damage={350,650,1000,1800}
local queue,processing={},false
local function burst(b)
  local radius=radii[b.tier]*math.sqrt(b.fraction)
  b.surface.create_entity({name='ifw-rotor-burst-'..b.tier,position=b.position})
  for i=1,4+b.tier*4 do
    local angle=i*2.3999632297287
    local reach=radius*(.35+.65*(i%4)/3)
    b.surface.create_entity({name='ifw-rotor-spark',position={
      x=b.position.x+math.cos(angle)*reach,y=b.position.y+math.sin(angle)*reach}})
  end
  for _,target in pairs(b.surface.find_entities_filtered({area={
    {b.position.x-radius,b.position.y-radius},{b.position.x+radius,b.position.y+radius}}})) do
    if target.valid and target.unit_number~=b.unit and target.health and target.health>0 and target.destructible then
      local box=target.bounding_box
      local dx=math.max(box.left_top.x-b.position.x,0,b.position.x-box.right_bottom.x)
      local dy=math.max(box.left_top.y-b.position.y,0,b.position.y-box.right_bottom.y)
      local distance=math.sqrt(dx*dx+dy*dy)
      local falloff=math.max(.15,1-distance/radius)
      local amount=damage[b.tier]*b.fraction*falloff
      if distance<=radius and amount>0 then
        target.damage(amount,b.force,'explosion')
      end
    end
  end
end
function M.explode(r)
  if r.exploded then return end
  r.exploded=true
  local e=r.entity
  local capacity=e.electric_buffer_size
  local energy=e.energy
  local fraction=capacity>0 and math.min(1,energy/capacity) or 0
  if fraction<.10 then return end
  queue[#queue+1]={surface=e.surface,position={x=e.position.x,y=e.position.y},
    force=e.force,unit=e.unit_number,tier=r.tier,fraction=fraction}
  if processing then return end
  processing=true
  local i=1
  while i<=#queue do burst(queue[i]); i=i+1 end
  queue={}; processing=false
end
return M
