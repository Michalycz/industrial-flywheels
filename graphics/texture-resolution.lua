local M={}
local reduced=settings.startup['ifw-texture-resolution'].value=='reduced'
function M.apply(s)
 if s.layers then for _,layer in ipairs(s.layers) do M.apply(layer) end end
 if not s.filename or not s.filename:find('/graphics/entity/',1,true) then return s end
 s.allow_forced_downscale=false
 if reduced then
  local w,h=s.width,s.height
  local old_scale=s.scale or 1
  s.filename=s.filename:gsub('/graphics/entity/','/graphics/entity/reduced/')
  s.width=math.ceil(w/2);s.height=math.ceil(h/2);s.scale=old_scale*2
  local shift=s.shift or {0,0}
  s.shift={shift[1]+(w%2)*old_scale/64,shift[2]+(h%2)*old_scale/64}
 end
 return s
end
return M
