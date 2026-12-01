local M={}
local graphics=require('graphics.generated')
local shared=require('shared')
local cap_leds=require('graphics.capacitor-leds')
local flywheel_offsets=require('graphics.flywheel-lights')
local function destroy(o) if o and o.valid then o.destroy() end end
function M.update_detail(r,active)
 local entity=r.entity
 local detail=r.tier and graphics.details[r.tier] or graphics.capacitor
 if not active or not detail or not entity.valid then
  destroy(r.detail_animation); r.detail_animation=nil; return
 end
 local name=r.tier and ('ifw-detail-'..r.tier) or 'ifw-capacitor-detail'
 if r.detail_animation and r.detail_animation.valid then return end
 r.detail_animation=rendering.draw_animation{animation=name,target={entity=entity},surface=entity.surface,
  render_layer='higher-object-above',animation_speed=detail.speed,animation_offset=entity.unit_number%shared.frame_count}
end
function M.clear(r)
 M.update_detail(r,false)
 destroy(r.power_glow);destroy(r.power_light)
 r.power_glow=nil;r.power_light=nil;r.glow_key=nil;r.power_glow_name=nil;r.power_glow_visible=nil
end
function M.update(r,active,energy,animate,force)
 local e=r.entity
 if not e or not e.valid then M.clear(r); return end
 if animate~=false then animate=settings.global['ifw-animate-rotors'].value end
 local stage=not r.tier and math.max(1,math.min(8,math.ceil(energy/math.max(1,e.electric_buffer_size)*8))) or nil
 local name
 if active then
  if r.tier then
   name='ifw-power-glow-'..r.tier
   if r.tier==4 and r.mode~='capacity' then name=name..'-'..r.mode end
  else name=(animate and 'ifw-capacitor-leds-' or 'ifw-capacitor-static-')..stage end
 end
 local key=(name or 'off')..':'..tostring(animate)
 if not force and r.glow_key==key then return end
 r.glow_key=key
 M.update_detail(r,active and animate)
 if not active then
  destroy(r.power_glow);destroy(r.power_light);r.power_glow=nil;r.power_light=nil;r.power_glow_name=nil
  return
 end
 if r.power_glow_name~=name or not r.power_glow or not r.power_glow.valid then
  destroy(r.power_glow)
  if not r.tier and animate then
   r.power_glow=rendering.draw_animation{animation=name,target={entity=e},surface=e.surface,render_layer='higher-object-above',animation_speed=cap_leds.speed,animation_offset=e.unit_number%shared.frame_count}
  else r.power_glow=rendering.draw_sprite{sprite=name,target={entity=e},surface=e.surface,render_layer='higher-object-above'} end
  r.power_glow_name=name
 end
 local color=r.tier==4 and shared.mode_colors[r.mode] or shared.mode_colors.capacity
 local offset=r.tier and flywheel_offsets[r.tier] or graphics.capacitor.lamp
 if not r.power_light or not r.power_light.valid then
  r.power_light=rendering.draw_light{sprite='utility/light_medium',target={entity=e,offset=offset},surface=e.surface,color=color,scale=r.tier and .58 or .75,intensity=.82,minimum_darkness=0}
 elseif r.light_mode~=r.mode then r.power_light.color=color end
 r.light_mode=r.mode
end
return M
