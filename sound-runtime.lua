local M={}
local prefix='ifw-sound-emitter-'
function M.is_emitter(e)
 return e and e.valid and e.name:sub(1,#prefix)==prefix
end
function M.clear(r)
 local s=r.sound_emitter
 if s and s.valid then s.destroy() end
 r.sound_emitter=nil
end
function M.update(r,active)
 if not r.tier then return end
 if not active then
  if r.sound_emitter then M.clear(r) end
  return
 end
 local s=r.sound_emitter
 if s and s.valid then return end
 local e=r.entity
 if not e.valid then return end
 s=e.surface.create_entity{name=prefix..r.tier,position=e.position,force=e.force,raise_built=false}
 if s then s.destructible=false;r.sound_emitter=s end
end
function M.cleanup()
 local names={}
 for tier=1,4 do names[tier]=prefix..tier end
 for _,surface in pairs(game.surfaces) do
  for _,e in pairs(surface.find_entities_filtered{name=names}) do e.destroy() end
 end
end
return M
