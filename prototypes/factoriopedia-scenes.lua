local M = {}
local shared = require('shared')
local graphics = require('graphics.generated')
local lights = require('graphics.flywheel-lights')
local leds = require('graphics.capacitor-leds')

local function exists(kind, name)
  return name and data.raw[kind] and data.raw[kind][name]
end
local function valid_ground(name)
  local t = exists('tile',name)
  if not t or t.fluid then return false end
  local l = (t.collision_mask or {}).layers or {}
  return not (l.water_tile or l.empty_space or l.out_of_map or l.object or l.player)
end
local function local_names(planet, kind)
  local p = exists('planet',planet)
  local g = p and p.map_gen_settings
  local a = g and g.autoplace_settings and g.autoplace_settings[kind]
  local names = {}
  for n in pairs(a and a.settings or {}) do names[#names+1]=n end
  table.sort(names)
  return names
end
local function matching(names, words, valid, limit)
  local list, seen = {}, {}
  for _,word in ipairs(words) do
    for _,n in ipairs(names) do
      if not seen[n] and n:lower():find(word,1,true) and valid(n) then
        list[#list+1]=n; seen[n]=true
        if #list>=limit then return list end
      end
    end
  end
  return list
end
local function filter(names, valid)
  local r={}; for _,n in ipairs(names) do if valid(n) then r[#r+1]=n end end; return r
end
local function is_deco(n) return exists('optimized-decorative',n) or exists('decorative',n) end
local function is_rock(n) return exists('simple-entity',n) or exists('tree',n) end
local function is_resource(n) return exists('resource',n) end
local function quoted_list(values)
  local q={}; for _,v in ipairs(values) do q[#q+1]=string.format('%q',v) end
  return '{'..table.concat(q,',')..'}'
end
local configs = {
  {planet='nauvis',tiles={'grass-1','grass-2','grass-3','dirt-3'}, resources={}, decor={'green-small-grass','green-asterisk','green-bush-mini','small-rock','tiny-rock'},rocks={'rock-medium'},day=.04},
  {planet='nauvis',tiles={'dirt-4','dirt-5','dry-dirt','sand-1'},resources={},decor={'brown-asterisk','brown-fluff','brown-carpet-grass','green-bush-mini','green-small-grass','small-rock','tiny-rock'},rocks={'rock-medium'},day=.31},
  {planet='fulgora',tiles={'fulgoran-sand','fulgoran-dust','fulgoran-rock','fulgoran-paving'},resources={},decor={'fulgoran-ruin-tiny','fulgoran-sand-decal','fulgoran-rock-small'},rocks={'fulgoran-ruin-small','fulgoran-ruin-medium'},day=.43},
  {planet='aquilo',tiles={'snow-flat','snow-crests','snow-lumpy','snow-patchy'},resources={},decor={'aqulio-ice-decal-blue','aqulio-snowy-decal','aqulio-ice-decal-white'},rocks={'lithium-iceberg-big'},day=.36},
  {planet='nauvis',tiles={'grass-2','dirt-3','grass-1','dirt-4'},resources={},decor={'green-small-grass','green-asterisk','brown-asterisk','small-rock','tiny-rock'},rocks={'rock-medium'},day=.09}
}
local function optional_config(planet)
  local ts=local_names(planet,'tile'); local es=local_names(planet,'entity'); local ds=local_names(planet,'decorative')
  local tiles=matching(ts,{'snow','ice','frost','ground','soil','rock'},valid_ground,4)
  if planet=='cabodle' or planet=='frozeta' then
    local stripe=matching(ts,{'strip','stri','band','vein'},valid_ground,1)[1]
    local ice=matching(ts,{'ice'},valid_ground,1)[1]
    local vanilla=valid_ground('ice-smooth') and 'ice-smooth' or valid_ground('ice-rough') and 'ice-rough' or ice
    local ground=tiles[1] or vanilla
    if ground and (stripe or ice) and vanilla then tiles={ground,stripe or ice,vanilla,tiles[4] or ground} end
  end
  if #tiles==0 then tiles=filter(ts,valid_ground) end
  local resources=matching(es,{'cryonite','kryonite','cryo','glac','ice','ore','deposit','mineral'},is_resource,1)
  if #resources==0 then resources=matching(es,{''},is_resource,1) end
  local rocks=matching(es,{'rock','stone','iceberg','crystal'},is_rock,3)
  local decor=matching(ds,{'snow','ice','frost','rock','stone','crystal'},is_deco,5)
  if #decor==0 then decor=matching(ds,{''},is_deco,5) end
  return {planet=planet,tiles=tiles,resources={},rocks=rocks,decor=decor,day=planet=='cabodle' and .5 or .39,snow=false,special=planet=='cabodle' and 'cabodle' or planet=='frozeta' and 'frozeta' or nil}
end

local function scene(name, c, tier)
  local cap = tier==5
  local planet=c.planet
  if not exists('planet',planet) then c=configs[1]; planet='nauvis' end
  local tiles=filter(c.tiles,valid_ground)
  if #tiles==0 then tiles=filter(local_names(planet,'tile'),valid_ground) end
  if #tiles==0 then tiles={'dirt-4'} end
  local resources=filter(c.resources,is_resource)
  local decor=filter(c.decor,is_deco)
  local rocks=filter(c.rocks,is_rock)
  if #decor<2 then
    local extra=matching(local_names(planet,'decorative'),{'snow','ice','ruin','rock','grass','sand','decal'},is_deco,5)
    local seen={}; for _,n in ipairs(decor) do seen[n]=true end
    for _,n in ipairs(extra) do if not seen[n] then decor[#decor+1]=n; seen[n]=true end end
  end
  local pos=cap and 0 or .5
  local offset=cap and graphics.capacitor.lamp or lights[tier]
  local speed=cap and 0 or shared.tiers[tier].rotations_per_second*shared.frame_count/60
  local dspeed=cap and graphics.capacitor.speed or graphics.details[tier].speed
  local init=string.format([[
    local surface=game.surfaces[1]
    local ground=%s
    local ores=%s
    local decor=%s
    local rocks=%s
    local px=%f
    local special=%q
    local tiles={}
    for x=-20,19 do
      for y=-15,14 do
        local n=1
        if #ground>1 then
          local v=math.sin(x*.31+y*.15)+math.cos(y*.55-x*.13)+.18*math.sin(x*2.7+y*1.6)
          if v>1.55 and #ground>=4 then n=4 elseif v>.66 then n=2 elseif v<-.90 and #ground>=3 then n=3 end
        end
        if special=='cabodle' or special=='frozeta' then
          local river=math.floor(-3+math.sin(x*.45)*1.5)
          local dy=math.abs(y-river)
          if dy<=1 and #ground>=2 then n=2 end
          if dy==2 and #ground>=3 then n=3 end
        end
        tiles[#tiles+1]={name=ground[n],position={x,y}}
      end
    end
    surface.set_tiles(tiles)
    surface.always_day=false
    surface.freeze_daytime=true
    surface.daytime=%f
    game.simulation.camera_position={px+.25,px-.18}
    game.simulation.camera_zoom=%f
    for i,ore in ipairs(ores) do
      if prototypes.entity[ore] then
        if prototypes.entity[ore].infinite_resource then
          pcall(function() local r=surface.create_entity{name=ore,position={px-4.8,px+.6},force='neutral'}; if r then r.amount=30000 end end)
        else
          for x=-6,-3 do for y=-2,2 do
            if ((x+4.8)/2.0)^2+((y-.4)/2.2)^2<1+.12*math.sin(x*4+y*7) then
              pcall(function() local r=surface.create_entity{name=ore,position={px+x+.5,px+y+.5},force='neutral'}; if r then r.amount=1400+((x*x+y*y)%%5)*270 end end)
            end
          end end
        end
      end
    end
    local ds={}
    if #decor>0 then
      for i=1,58 do
        local x=px+((i*73)%%199)/15-6.6
        local y=px+((i*47)%%101)/15-3.3
        if math.abs(x-px)>2.1 or math.abs(y-px)>2.0 then
          ds[#ds+1]={name=decor[(i-1)%%#decor+1],position={x,y},amount=1+(i%%2)}
        end
      end
    end
    if #ds>0 then pcall(function() surface.create_decoratives{check_collision=true,decoratives=ds} end) end
    for i,rock in ipairs(rocks) do
      pcall(function() surface.create_entity{name=rock,position={px+2.7+(i-1)*1.1,px-1.4+(i-1)*1.3},force='neutral'} end)
      if special=='cabodle' or special=='frozeta' then
        pcall(function() surface.create_entity{name=rock,position={px-3.6+(i-1)*.5,px+1.8+(i-1)*.55},force='neutral'} end)
      end
    end
    local e=surface.create_entity{name=%q,position={px,px},force='player'}
    if e and e.valid then
      e.destructible=false
      e.energy=e.electric_buffer_size or 0
      local target={entity=e}
      local animation_enabled=true
      local ok,value=pcall(function() return settings.global['ifw-animate-rotors'].value end)
      if ok then animation_enabled=value end
      if %s then
        if animation_enabled then
          rendering.draw_animation{animation='ifw-capacitor-leds-8',target=target,surface=surface,render_layer='higher-object-above',animation_speed=%f}
          rendering.draw_animation{animation='ifw-capacitor-detail',target=target,surface=surface,render_layer='higher-object-above',animation_speed=%f}
        else
          rendering.draw_sprite{sprite='ifw-capacitor-static-8',target=target,surface=surface,render_layer='higher-object-above'}
        end
      else
        if animation_enabled then
          rendering.draw_animation{animation=%q,target=target,surface=surface,render_layer='higher-object-above',animation_speed=%f}
          rendering.draw_animation{animation=%q,target=target,surface=surface,render_layer='higher-object-above',animation_speed=%f}
        end
        rendering.draw_sprite{sprite=%q,target=target,surface=surface,render_layer='higher-object-above'}
      end
      rendering.draw_light{sprite='utility/light_medium',target={entity=e,offset={%f,%f}},surface=surface,color={r=.12,g=1,b=.58},scale=%f,intensity=.82,minimum_darkness=0}
    end
  ]],quoted_list(tiles),quoted_list(resources),quoted_list(decor),quoted_list(rocks),pos,c.special or '',c.day,cap and 2.6 or 2.3,name,tostring(cap),leds.speed,graphics.capacitor.speed,'ifw-rotor-'..tier,speed,'ifw-detail-'..tier,dspeed,'ifw-power-glow-'..tier,offset[1],offset[2],cap and .75 or .58)
  local update=string.format([[
    if game.tick %% 30==0 then
      local s=game.surfaces[1]
      local e=s.find_entity(%q,{%f,%f})
      if e and e.valid then e.energy=e.electric_buffer_size or 0 end
    end
  ]],name,pos,pos)
  if planet=='fulgora' and data.raw.lightning then
    local names={}; for n in pairs(data.raw.lightning) do names[#names+1]=n end; table.sort(names)
    if #names>0 then update=update..string.format([[
      if game.tick %% 320==100 then
        pcall(function() game.surfaces[1].execute_lightning{name=%q,position={7.8,-2.5}} end)
      end
    ]],names[1]) end
  end
  return {planet=planet,checkboard=true,hide_factoriopedia_gradient=true,hide_health_bars=true,
    mute_alert_sounds=true,mute_wind_sounds=false,init=init,update=update}
end
function M.apply(branch)
  local entities=data.raw.accumulator
  local cold=configs[4]
  if branch=='cabodle' and exists('planet','cabodle') then cold=optional_config('cabodle')
  elseif branch=='secretas' and exists('planet','frozeta') then cold=optional_config('frozeta') end
  for i=1,4 do
    local name='ifw-flywheel-'..i
    if entities[name] then entities[name].factoriopedia_simulation=scene(name,i==4 and cold or configs[i],i) end
  end
  local name=shared.capacitor_name
  if entities[name] then entities[name].factoriopedia_simulation=scene(name,configs[5],5) end
end
return M
