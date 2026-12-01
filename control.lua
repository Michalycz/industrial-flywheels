local shared = require('shared')
local loss = require('loss')
local safety = require('safety')
local indicator_glow=require('indicator-glow')
local sound_runtime=require('sound-runtime')
local refresh_gui
local configure
local loss_sample_tick, live_own_loss, live_regular_loss
local function apply_loss(r,energy)
  local enabled=storage.losses_enabled
  if r.kind=='losses' then enabled=storage.regular_losses_enabled end
  if not enabled then return 0 end
  if loss_sample_tick~=game.tick then
    loss_sample_tick=game.tick
    live_own_loss=settings.global['ifw-self-discharge'].value
    live_regular_loss=settings.global['ifw-regular-accumulator-discharge'].value
  end
  if (r.kind=='losses' and not live_regular_loss) or (r.kind~='losses' and not live_own_loss) then
    r.loss_tick=game.tick
    return 0
  end
  local minutes=r.tier and shared.tiers[r.tier].loss_minutes or r.kind=='capacitors' and 20 or storage.loss_minutes
  local lost=loss.apply(r,game.tick,minutes,true,r.kind~='losses',energy)
  if lost>0 then
    if r.kind~='losses' then storage.own_loss_joules=(storage.own_loss_joules or 0)+lost end
    if r.previous then r.previous=math.max(0,r.previous-lost) end
  end
  return lost
end
local function bucket_add(r,kind)
  r.kind=kind; r.unit=r.entity.unit_number
  if kind=='losses' then
    r.bucket=r.unit%shared.loss_slots
    storage.loss_buckets[r.bucket][r.unit]=r
  else
    r.bucket=r.unit%shared.fast_slots
    storage.buckets[r.bucket][kind][r.unit]=r
  end
end
local function bucket_remove(r,unit)
  if r.kind=='losses' then storage.loss_buckets[r.bucket][unit]=nil
  else storage.buckets[r.bucket][r.kind][unit]=nil end
end
local function loss_enabled() return settings.global['ifw-self-discharge'].value end
local function regular_loss_enabled() return settings.global['ifw-regular-accumulator-discharge'].value end
local range_colors={blue={r=.15,g=.65,b=1,a=.82},green={r=.18,g=.92,b=.42,a=.82},orange={r=1,g=.56,b=.14,a=.82},yellow={r=.98,g=.9,b=.22,a=.82},red={r=1,g=.26,b=.26,a=.82},magenta={r=.92,g=.3,b=1,a=.82},cyan={r=.2,g=1,b=.95,a=.82},white={r=1,g=1,b=1,a=.82}}
local function selected_range_color(player)
  local s=settings.get_player_settings(player)['ifw-range-color']
  local key=s and s.value or 'blue'
  return range_colors[key] or range_colors.blue
end
local function destroy_animation(r)
  if r.animation and r.animation.valid then
    r.phase=((r.phase or 0)+(game.tick-(r.last_tick or game.tick))*(r.speed or 0))%shared.frame_count
    r.animation.destroy()
  end
  r.speed=0; r.last_tick=game.tick
  r.animation=nil
end
local function animate(r,energy,enabled)
  if enabled~=false then enabled=settings.global['ifw-animate-rotors'].value end
  local charge = energy or r.entity.energy
  enabled = enabled and charge > 1
  if not enabled then
    if r.animation then destroy_animation(r) end
    r.phase=0
    return
  end
  if not r.animation or not r.animation.valid then
    r.animation=rendering.draw_animation({animation='ifw-rotor-'..r.tier,target={entity=r.entity},surface=r.entity.surface,
      render_layer='higher-object-above',animation_speed=0,animation_offset=r.phase or 0})
    r.speed=0; r.last_tick=game.tick
  end
  local cap=r.entity.electric_buffer_size or 0
  local fraction=cap>0 and math.min(1,math.max(0,charge/cap)) or 0
  local speed=fraction>1e-6 and shared.tiers[r.tier].rotations_per_second*shared.frame_count/60*math.sqrt(fraction) or 0
  if math.abs(speed-(r.speed or 0))>0.002 or (speed>0 and (r.speed or 0)==0) then
    local phase=((r.phase or 0)+(game.tick-(r.last_tick or game.tick))*(r.speed or 0))%shared.frame_count
    r.animation.animation_speed=speed
    r.animation.animation_offset=(phase-game.tick*speed)%shared.frame_count
    r.phase=phase; r.last_tick=game.tick; r.speed=speed
  end
end
local function position_key(surface,force,pos)
  return surface..':'..force..':'..pos.x..':'..pos.y
end
local function unindex(r)
  if r.position_key and storage.positions[r.position_key]==r.unit then storage.positions[r.position_key]=nil end
  r.position_key=nil
end
local function remember(r)
  local e=r.entity
  if r.tier==4 then unindex(r) end
  r.position={x=e.position.x,y=e.position.y}; r.surface_index=e.surface.index; r.force_index=e.force.index
  if r.tier==4 then
    r.position_key=position_key(r.surface_index,r.force_index,r.position)
    storage.positions[r.position_key]=e.unit_number
  end
end
local function mark_neighbours(position,surface_index)
  local surface=game.surfaces[surface_index]
  if not surface then return end
  for _,e in pairs(surface.find_entities_filtered({type='accumulator',area={{position.x-7.5,position.y-7.5},{position.x+7.5,position.y+7.5}}})) do
    if shared.identify(e.name) then storage.dirty[e.unit_number]=true end
  end
end
local function supported(name)
  return name=='accumulator' or (settings.global['ifw-modded-accumulator-losses'].value and storage.extra_accumulators[name])
end
local function track(e,mode)
  if not e or not e.valid or e.type~='accumulator' or not e.unit_number then return end
  local tier,encoded=shared.identify(e.name)
  if tier==4 and not mode then
    local old=storage.flywheels[storage.positions[position_key(e.surface.index,e.force.index,e.position)] or 0]
    if old and not old.entity.valid then mode=old.mode end
  end
  if tier then mode=(tier==4 and (mode=='capacity' or mode=='balanced' or mode=='speed')) and mode or encoded end
  local kind=tier and 'flywheels' or e.name==shared.capacitor_name and 'capacitors'
    or e.type=='accumulator' and storage.regular_losses_enabled and supported(e.name) and 'losses'
  if not kind or storage[kind][e.unit_number] then return end
  local r={entity=e,tier=tier,mode=encoded,requested_mode=tier==4 and mode~=encoded and mode or nil,phase=0,speed=0,last_tick=game.tick,
    previous=e.energy,loss_tick=game.tick,banks={},reconcile_tick=game.tick}
  remember(r); storage[kind][e.unit_number]=r; bucket_add(r,kind)
  if kind=='losses' then storage.loss_count=storage.loss_count+1
  else storage.device_count=storage.device_count+1 end
  if kind~='losses' then
    indicator_glow.update(r,e.energy>1,e.energy)
  end
  if tier then storage.dirty[e.unit_number]=true; animate(r); sound_runtime.update(r,e.energy>1)
  elseif kind=='capacitors' and not storage.rebuilding then mark_neighbours(r.position,r.surface_index) end
  if not storage.rebuilding then configure() end
end
local function bank_list(r)
  local e=r.entity; local half=1.5+shared.tiers[r.tier].radius
  local pos=e.position; local x,y=pos.x,pos.y; local banks={}
  for _,b in pairs(e.surface.find_entities_filtered({name=shared.capacitor_name,force=e.force,area={{x-half-1,y-half-1},{x+half+1,y+half+1}}})) do
    local bp=b.position
    if math.abs(bp.x-x)<=half+1e-6 and math.abs(bp.y-y)<=half+1e-6 then
      local unit=b.unit_number
      if not storage.capacitors[unit] then track(b) end
      banks[#banks+1]=unit
    end
  end
  table.sort(banks); return banks
end
local function replace_state(r,mode,banks)
  local old=r.entity; local name=shared.variant_name(r.tier,mode,banks)
  if name==old.name then r.mode=mode; return true end
  local _,old_mode,old_banks=shared.identify(old.name)
  local nominal=shared.parameters(r.tier,old_mode,old_banks)
  local wanted=shared.parameters(r.tier,mode,banks)
  if old.energy>wanted*old.electric_buffer_size/nominal then return false,'too-much-energy' end
  apply_loss(r)
  local unit,energy,health=old.unit_number,old.energy,old.health; local viewers={}
  local cb=old.get_control_behavior()
  local signal=cb and cb.output_signal
  local wires={}
  for id,connector in pairs(old.get_wire_connectors(false)) do
    for _,connection in pairs(connector.connections) do
      local other=connection.target
      if other.valid and other.owner~=old then
        wires[#wires+1]={id=id,owner=other.owner,other_id=other.wire_connector_id,origin=connection.origin}
      end
    end
  end
  local deconstruction=old.to_be_deconstructed()
  local upgrade,upgrade_quality=old.get_upgrade_target()
  for index in pairs(storage.gui) do
    local p=game.get_player(index); if p and p.opened==old then viewers[#viewers+1]=index end
  end
  local new=old.surface.create_entity({name=name,position=old.position,force=old.force,direction=old.direction,
    quality=old.quality,fast_replace=true,spill=false,raise_built=false})
  if not new then return false end
  destroy_animation(r); indicator_glow.clear(r); bucket_remove(r,unit); storage.flywheels[unit]=nil; storage.dirty[unit]=nil
  unindex(r)
  r.entity=new; r.mode=mode; new.energy=energy
  if health then new.health=health end
  if cb then
    local new_cb=new.get_or_create_control_behavior()
    if new_cb then new_cb.output_signal=signal end
  end
  for _,w in ipairs(wires) do
    if w.owner.valid then
      local a=new.get_wire_connector(w.id,true); local b=w.owner.get_wire_connector(w.other_id,true)
      if a and b and not a.is_connected_to(b,w.origin) then a.connect_to(b,false,w.origin) end
    end
  end
  if deconstruction then new.order_deconstruction(new.force) end
  if upgrade then new.order_upgrade({force=new.force,target={name=upgrade.name,quality=upgrade_quality}}) end
  r.previous=new.energy; r.loss_tick=game.tick; r.rotor_energy=nil; remember(r)
  storage.flywheels[new.unit_number]=r; bucket_add(r,'flywheels')
  animate(r); indicator_glow.update(r,new.energy>1,new.energy)
  for _,index in ipairs(viewers) do local p=game.get_player(index); p.opened=new; if refresh_gui then refresh_gui(p,true) end end
  return true
end
local function update_links(r,refresh)
  if refresh or not r.candidates then r.candidates=bank_list(r) end
  if #r.candidates==0 and #r.banks==0 and not r.pending_banks and not r.requested_mode then
    local _,mode,count=shared.identify(r.entity.name)
    if count==0 and mode==r.mode then return end
  end
  local e=r.entity
  local network=e.electric_network_id
  local banks={}
  if network and network~=0 then
    for _,unit in ipairs(r.candidates) do
      local b=storage.capacitors[unit]
      if b and b.entity.valid then
        local ce=b.entity
        if ce.force==e.force and ce.surface==e.surface and ce.electric_network_id==network then
          banks[#banks+1]=unit
          if #banks>=shared.max_banks then break end
        end
      end
    end
  end
  r.banks=banks
  local count=#banks
  if r.requested_mode then
    if replace_state(r,r.requested_mode,count) then r.requested_mode=nil;r.pending_banks=nil;return end
  end
  local _,actual_mode,actual=shared.identify(r.entity.name)
  if actual==count and actual_mode==r.mode then r.pending_banks=nil; return end
  local ok=replace_state(r,r.mode,count)
  r.pending_banks=not ok and count or nil
end
local function supply_banks(r,amount,known_energy)
  local e=r.entity; local energy=known_energy or e.energy
  local limit=e.electric_buffer_size
  if r.pending_banks then
    local _,mode,banks=shared.identify(e.name)
    limit=limit*shared.parameters(r.tier,mode,r.pending_banks)/shared.parameters(r.tier,mode,banks)
  end
  amount=math.min(amount,limit-energy)
  if amount<=0 then return energy end
  local network=e.electric_network_id
  if not network or network==0 then return energy end
  local force=e.force
  for _,unit in ipairs(r.banks) do
    local b=storage.capacitors[unit]
    if b and b.entity.valid then
      local entity=b.entity
      if entity.electric_network_id==network and entity.force==force then
        local bank_energy=entity.energy
        bank_energy=math.max(0,bank_energy-apply_loss(b,bank_energy))
        local move=math.min(amount,bank_energy)
        if move>0 then
          entity.energy=bank_energy-move; energy=energy+move; amount=amount-move
          b.previous=bank_energy-move
        end
      end
    end
    if amount<=.0001 then break end
  end
  if energy~=known_energy then e.energy=energy end
  return energy
end
local function remove(unit,kind)
  local r=storage[kind][unit]; if not r then return end
  indicator_glow.clear(r)
  if kind=='flywheels' then
    sound_runtime.clear(r); destroy_animation(r); unindex(r); storage.dirty[unit]=nil
    if r.fast_active then storage.fast_count=math.max(0,storage.fast_count-1);r.fast_active=nil;storage.schedule_dirty=true end
  end
  bucket_remove(r,unit)
  storage[kind][unit]=nil
  if kind=='losses' then storage.loss_count=storage.loss_count-1
  else storage.device_count=storage.device_count-1 end
  if kind=='capacitors' then mark_neighbours(r.position,r.surface_index) end
  if not storage.rebuilding then configure() end
end
local function reconcile(r)
  local e=r.entity
  local pos=e.position
  if pos.x~=r.position.x or pos.y~=r.position.y or e.surface.index~=r.surface_index or e.force.index~=r.force_index then
    if r.tier then sound_runtime.clear(r); destroy_animation(r) end
    indicator_glow.clear(r)
    mark_neighbours(r.position,r.surface_index); remember(r); mark_neighbours(r.position,r.surface_index)
    if r.tier then storage.dirty[e.unit_number]=true end
  end
end
local function formatted(v,unit)
  if v>=1e9 then return string.format('%.2f G%s',v/1e9,unit) end
  if v>=1e6 then return string.format('%.2f M%s',v/1e6,unit) end
  if v>=1e3 then return string.format('%.2f k%s',v/1e3,unit) end
  return string.format('%.2f %s',v,unit)
end
local function actual_power(e)
  local tier,mode,banks=shared.identify(e.name)
  local _,output,input=shared.parameters(tier,mode,banks)
  local source=e.prototype.electric_energy_source_prototype
  local normal_out=source.get_output_flow_limit('normal')
  local normal_in=source.get_input_flow_limit('normal')
  if normal_out>0 then output=output*source.get_output_flow_limit(e.quality)/normal_out end
  if normal_in>0 then input=input*source.get_input_flow_limit(e.quality)/normal_in end
  return output,input
end
local function set_mode(r,mode,player)
  if r.tier~=4 or (mode~='capacity' and mode~='balanced' and mode~='speed') then return false,'invalid-mode' end
  r.requested_mode=nil
  update_links(r,true)
  local e=r.entity; local _,old_mode,old_banks=shared.identify(e.name)
  local nominal=shared.parameters(4,old_mode,old_banks); local wanted=shared.parameters(4,mode,math.min(#r.banks,shared.max_banks))
  local limit=wanted*e.electric_buffer_size/nominal
  if e.energy>limit then
    if player then player.print({'ifw-gui.discharge-first',formatted(limit,'J')}) end
    return false,'too-much-energy'
  end
  local ok,reason=replace_state(r,mode,math.min(#r.banks,shared.max_banks))
  if ok then r.pending_banks=nil end
  return ok,reason
end
refresh_gui=function(player,recreate)
  local e=player.opened; local panel=player.gui.relative['ifw-panel']; local r
  if e and e.valid and e.object_name=='LuaEntity' and e.unit_number then
    r=storage.flywheels[e.unit_number] or storage.capacitors[e.unit_number]
  end
  if not r then if panel then panel.destroy() end; storage.gui[player.index]=nil; return end
  if recreate and panel then panel.destroy(); panel=nil end
  if not r.tier then
    if panel and not panel['ifw-cap-charge'] then panel.destroy();panel=nil end
    if not panel then
      panel=player.gui.relative.add{type='frame',name='ifw-panel',direction='vertical',caption={'ifw-gui.cap-title'},anchor={gui=defines.relative_gui_type.accumulator_gui,position=defines.relative_gui_position.right}}
      panel.style.minimal_width=285
      for _,name in ipairs({'ifw-cap-charge','ifw-cap-links','ifw-cap-status','ifw-cap-losses'}) do
        local label=panel.add{type='label',name=name};label.style.single_line=false;label.style.maximal_width=320
      end
    end
    local count=0
    for _,near in pairs(e.surface.find_entities_filtered{type='accumulator',position=e.position,radius=10}) do
      local fw=near.unit_number and storage.flywheels[near.unit_number]
      if fw then for _,u in ipairs(fw.banks) do if u==e.unit_number then count=count+1;break end end end
    end
    local cap=e.electric_buffer_size
  local energy=e.energy
  local shown=energy>=cap*.9995 and cap or energy
  panel['ifw-cap-charge'].caption={'ifw-gui.cap-charge',formatted(shown,'J'),formatted(cap,'J')}
    panel['ifw-cap-links'].caption={'ifw-gui.cap-links',count}
    panel['ifw-cap-status'].caption={(not e.electric_network_id or e.electric_network_id==0) and 'ifw-gui.cap-disconnected' or 'ifw-gui.cap-ready'}
    panel['ifw-cap-losses'].caption=loss_enabled() and {'ifw-gui.cap-losses',formatted(loss.rate(e,20,true),'W')} or {'ifw-gui.losses-off'}
    storage.gui[player.index]=true;return
  end
  if panel and panel['ifw-cap-charge'] then panel.destroy();panel=nil end
  if not panel then
    panel=player.gui.relative.add({type='frame',name='ifw-panel',direction='vertical',caption={'ifw-gui.title'},
      anchor={gui=defines.relative_gui_type.accumulator_gui,position=defines.relative_gui_position.right}})
    panel.style.minimal_width=285
    for _,name in ipairs({'capacity','power','input','banks','radius','losses','pending'}) do
      local label=panel.add({type='label',name=name})
      label.style.single_line=false; label.style.maximal_width=320
    end
    if r.tier==4 then
      panel.add({type='line'}); panel.add({type='label',caption={'ifw-gui.mode'}})
      panel.add({type='drop-down',name='ifw-mode',items={{'ifw-gui.capacity-mode'},{'ifw-gui.balanced-mode'},{'ifw-gui.speed-mode'}},selected_index=r.mode=='speed' and 3 or r.mode=='balanced' and 2 or 1})
      local note=panel.add({type='label',caption={'ifw-gui.mode-hint'}}); note.style.single_line=false; note.style.maximal_width=285
    end
  end
  local power,input=actual_power(e)
  panel.capacity.caption={'ifw-gui.capacity',formatted(e.electric_buffer_size,'J')}
  panel.power.caption={'ifw-gui.power',formatted(power,'W')}
  panel.input.caption={'ifw-gui.input',formatted(input,'W')}
  panel.pending.caption=r.pending_banks and {'ifw-gui.capacity-pending'} or ''
  panel.banks.caption={'ifw-gui.banks',#r.banks}; panel.radius.caption={'ifw-gui.radius',shared.tiers[r.tier].radius}
  local rate=storage.losses_enabled and loss.rate(e,shared.tiers[r.tier].loss_minutes,true) or 0
  panel.losses.caption=storage.losses_enabled and {'ifw-gui.losses-on',string.format('%.2f',shared.tiers[r.tier].loss_minutes*loss.quality_multiplier(e.quality)),formatted(rate,'W'),string.format('%.1f',rate>0 and e.energy/rate or 0)} or {'ifw-gui.losses-off'}
  if panel['ifw-mode'] then panel['ifw-mode'].selected_index=r.mode=='speed' and 3 or r.mode=='balanced' and 2 or 1 end
  storage.gui[player.index]=true
end
local function sync_device_settings(force)
  if force then loss_sample_tick=nil end
  local losses=loss_enabled()
  if force or storage.losses_enabled~=losses then
    storage.losses_enabled=losses
    for _,kind in ipairs({'flywheels','capacitors'}) do
      for _,r in pairs(storage[kind]) do r.loss_tick=game.tick end
    end
  end
  local enabled=settings.global['ifw-animate-rotors'].value
  if force or storage.animate_rotors~=enabled then
    storage.animate_rotors=enabled
    if not enabled then
      for _,o in pairs(rendering.get_all_objects(script.mod_name)) do
        if o.valid and o.type=='animation' then o.destroy() end
      end
    end
    for _,kind in ipairs({'flywheels','capacitors'}) do
      for _,r in pairs(storage[kind]) do
        if r.entity.valid then
          local energy=r.entity.energy
          if r.tier then
            animate(r,energy,enabled)
            r.rotor_energy=enabled and energy or nil
          end
          indicator_glow.update(r,energy>1,energy,enabled,true)
        end
      end
    end
  end
end
local records={}
local function update_interval()
  if storage.device_count==0 then return 0 end
  if storage.device_count<=12 then return storage.fast_count>0 and 10 or 30 end
  return storage.fast_count>0 and shared.fast_tick or 6
end
local function update_all()
  local tick=game.tick
  sync_device_settings()
  local animate_rotors=storage.animate_rotors
  local interval=update_interval()
  if interval==0 then return end
  local bucket=storage.device_count<=12 and storage or storage.buckets[math.floor(tick/interval)%shared.fast_slots]
  for _,kind in ipairs({'flywheels','capacitors'}) do
    for _,r in pairs(bucket[kind]) do records[#records+1]=r end
    for index,r in ipairs(records) do
      records[index]=nil
      local e=r.entity
      if e.valid then
        local verify=tick-(r.reconcile_tick or 0)>=60
        if verify then
          reconcile(r);r.reconcile_tick=tick
        end
        local dirty=kind=='flywheels' and storage.dirty[r.unit]
        local fast=kind=='flywheels' and (#r.banks>0 or r.pending_banks~=nil)
        if verify or dirty or fast or tick>=(r.next_sample or 0) then
        r.next_sample=tick+30
        local energy=e.energy
        local used=kind=='flywheels' and math.max(0,(r.previous or energy)-energy) or 0
        energy=math.max(0,energy-apply_loss(r,energy))
        if kind=='flywheels' then
          -- A capacitor is allowed to supply multiple flywheels; energy is subtracted once per transfer.
          if used>.01 and #r.banks>0 then energy=supply_banks(r,used,energy) end
          if dirty or verify then
            storage.dirty[r.unit]=nil
            update_links(r,dirty)
            if r.entity~=e then e=r.entity;energy=e.energy end
          elseif r.pending_banks then
            local count=r.pending_banks
            local _,mode,actual=shared.identify(e.name)
            local limit=e.electric_buffer_size*shared.parameters(r.tier,mode,count)/shared.parameters(r.tier,mode,actual)
            if energy<=limit and replace_state(r,r.mode,count) then r.pending_banks=nil;e=r.entity;energy=e.energy end
          end
          if animate_rotors then
            if verify or (r.rotor_energy or 0)==0 and energy>1 or energy<=1 and r.animation or energy~=r.rotor_energy and tick>=(r.next_rotor or 0) then
              animate(r,energy,true);r.rotor_energy=energy;r.next_rotor=tick+30
            end
          elseif r.animation then animate(r,energy,false);r.rotor_energy=nil end
        end
        if verify or r.visual_active~=(energy>1) or (kind=='capacitors' and energy~=r.previous) or r.visual_mode~=r.mode then
          indicator_glow.update(r,energy>1,energy,animate_rotors,false)
          r.visual_active=energy>1;r.visual_mode=r.mode
        end
        r.previous=energy
        if kind=='flywheels' then
          local audible=energy>1
          if verify or r.audible~=audible then
            sound_runtime.update(r,audible);r.audible=audible
          end
          local active=#r.banks>0 or r.pending_banks~=nil
          if active~=(r.fast_active==true) then
            r.fast_active=active
            storage.fast_count=storage.fast_count+(active and 1 or -1)
            storage.schedule_dirty=true
          end
        end
        end
      else remove(r.unit,kind) end
    end
  end
  if tick%30==0 and next(storage.gui) then
    for index in pairs(storage.gui) do
      local p=game.get_player(index); if p then refresh_gui(p) else storage.gui[index]=nil end
    end
  end
  if storage.schedule_dirty then storage.schedule_dirty=nil;configure() end
end
local function update_regular_losses()
  local bucket=storage.loss_buckets[storage.loss_slot]
  storage.loss_slot=(storage.loss_slot+1)%shared.loss_slots
  for unit,r in pairs(bucket) do
    if r.entity.valid then apply_loss(r)
    else remove(unit,'losses') end
  end
end
local configured_interval,configured_losses
local function update_ten()
  if update_interval()==10 then update_all() end
  if storage.loss_count>0 then update_regular_losses() end
end
configure=function()
  local interval=update_interval()
  local regular=storage.loss_count>0
  if interval==configured_interval and regular==configured_losses then return end
  configured_interval,configured_losses=interval,regular
  script.on_event(defines.events.on_tick,nil)
  script.on_nth_tick(2,interval==2 and update_all or nil)
  script.on_nth_tick(6,interval==6 and update_all or nil)
  script.on_nth_tick(30,interval==30 and update_all or nil)
  script.on_nth_tick(10,(interval==10 or regular) and update_ten or nil)
end
local function sync_researched_recipes()
  for _,force in pairs(game.forces) do
    for index=1,4 do
      local name='ifw-flywheel-'..index
      local technology=force.technologies[name]
      if technology and technology.researched then
        local recipe=force.recipes[name]
        if recipe then recipe.enabled=true end
        if index==1 and force.recipes[shared.capacitor_name] then
          force.recipes[shared.capacitor_name].enabled=true
        end
      end
    end
  end
end
local function rebuild()
  local previous=storage.flywheels or {}
  for _,kind in ipairs({'flywheels','capacitors'}) do
    for _,r in pairs(storage[kind] or {}) do
      if kind=='flywheels' then destroy_animation(r) end
      indicator_glow.clear(r)
    end
  end
  rendering.clear(script.mod_name)
  sound_runtime.cleanup()
  for _,r in pairs(previous) do
    if r.alarm_output and r.alarm_output.valid then r.alarm_output.destroy() end
  end
  for _,player in pairs(game.players) do
    local panel=player.gui.relative['ifw-panel']; if panel then panel.destroy() end
  end
  storage.ifw_schema=shared.schema
  storage.own_loss_joules=storage.own_loss_joules or 0
  loss_sample_tick=nil
  log('IFW build='..shared.build..' / settings: animations='..tostring(settings.global['ifw-animate-rotors'].value)..' / self-discharge='..tostring(loss_enabled()))
  storage.animate_rotors=settings.global['ifw-animate-rotors'].value
  storage.losses_enabled=loss_enabled(); storage.regular_losses_enabled=regular_loss_enabled()
  storage.loss_minutes=settings.global['ifw-accumulator-loss-minutes'].value
  storage.buckets={}; storage.loss_buckets={}
  for i=0,shared.fast_slots-1 do storage.buckets[i]={flywheels={},capacitors={}} end
  for i=0,shared.loss_slots-1 do storage.loss_buckets[i]={} end
  storage.loss_slot=0; storage.fast_count=0; storage.schedule_dirty=nil; storage.device_count=0; storage.loss_count=0; storage.rebuilding=true
  storage.flywheels={}; storage.capacitors={}; storage.losses={}; storage.dirty={}; storage.gui={}; storage.extra_accumulators={}; storage.ranges={}; storage.positions={}
  local supported_mods={['Accumulator-V2']='accumulator-v2',['snouz-big-accumulator']='big-accumulator'}
  for mod,name in pairs(supported_mods) do
    if script.active_mods[mod] and prototypes.entity[name] then storage.extra_accumulators[name]=true end
  end
  local names={shared.capacitor_name}
  for name in pairs(prototypes.get_entity_filtered{{filter='type',type='accumulator'}}) do
    if shared.identify(name) or (storage.regular_losses_enabled and supported(name)) then names[#names+1]=name end
  end
  for _,surface in pairs(game.surfaces) do
    for _,e in pairs(surface.find_entities_filtered({name=names})) do
      local old=previous[e.unit_number];track(e,old and old.mode)
    end
  end
  storage.rebuilding=nil
  sync_researched_recipes()
  for _,player in pairs(game.players) do refresh_gui(player,true) end
  configure()
end
script.on_init(rebuild); script.on_configuration_changed(rebuild)
script.on_load(function()
  if storage.ifw_schema~=shared.schema then
    script.on_event(defines.events.on_tick,function()
      script.on_event(defines.events.on_tick,nil)
      rebuild()
    end)
  else configure() end
end)
local function built(event) track(event.entity,event.tags and event.tags.ifw_mode) end
for _,name in ipairs({'on_built_entity','on_robot_built_entity','script_raised_built','script_raised_revive','on_space_platform_built_entity'}) do
  local id=defines.events[name]
  if id then script.on_event(id,built,{{filter='type',type='accumulator'}}) end
end
local clone_filters={{filter='type',type='accumulator'}}
for tier=1,4 do clone_filters[#clone_filters+1]={filter='name',name='ifw-sound-emitter-'..tier} end
script.on_event(defines.events.on_entity_cloned,function(event)
  if sound_runtime.is_emitter(event.destination) then event.destination.destroy(); return end
  local old=event.source and storage.flywheels[event.source.unit_number]; track(event.destination,old and old.mode)
end,clone_filters)
local function removed(event)
  local e=event.entity
  if not e or not e.valid then return end
  local unit=e.unit_number
  if storage.flywheels[unit] then remove(unit,'flywheels')
  elseif storage.capacitors[unit] then remove(unit,'capacitors')
  elseif storage.losses[unit] then remove(unit,'losses') end
end
for _,name in ipairs({'on_player_mined_entity','on_robot_mined_entity','script_raised_destroy','on_space_platform_mined_entity'}) do
  local id=defines.events[name]
  if id then script.on_event(id,removed,{{filter='type',type='accumulator'}}) end
end
script.on_event(defines.events.on_entity_died,function(event)
  local e=event.entity
  local r=e and e.valid and storage.flywheels[e.unit_number]
  if not r then removed(event);return end
  safety.explode(r)
  remove(r.unit,'flywheels')
end,{{filter='type',type='accumulator'}})
for _,name in ipairs({'script_raised_teleported','on_entity_force_changed'}) do
  if defines.events[name] then script.on_event(defines.events[name],function(event)
    local e=event.entity; if not e or not e.valid then return end
    local r=storage.flywheels[e.unit_number] or storage.capacitors[e.unit_number]; if r then reconcile(r) end
  end) end
end
local function refresh_regular_tracking()
  for unit,r in pairs(storage.losses) do
    bucket_remove(r,unit)
    storage.losses[unit]=nil
  end
  storage.loss_count=0
  storage.loss_slot=0
  storage.regular_losses_enabled=regular_loss_enabled()
  if storage.regular_losses_enabled then
    local names={'accumulator'}
    if settings.global['ifw-modded-accumulator-losses'].value then
      for name in pairs(storage.extra_accumulators) do names[#names+1]=name end
    end
    storage.rebuilding=true
    for _,surface in pairs(game.surfaces) do
      for _,e in pairs(surface.find_entities_filtered({name=names})) do track(e) end
    end
    storage.rebuilding=nil
  end
  configure()
end
script.on_event(defines.events.on_runtime_mod_setting_changed,function(event)
  if event.setting=='ifw-self-discharge' or event.setting=='ifw-animate-rotors' then
    local value=settings.global[event.setting].value
    storage.ifw_setting_events=(storage.ifw_setting_events or 0)+1
    storage.ifw_last_setting_event=event.setting..'='..tostring(value)..', player='..tostring(event.player_index)..', tick='..game.tick
    log('IFW native setting event: '..storage.ifw_last_setting_event..', type='..tostring(event.setting_type))
    loss_sample_tick=nil
    sync_device_settings(false)
  elseif event.setting=='ifw-regular-accumulator-discharge' or event.setting=='ifw-modded-accumulator-losses' then
    loss_sample_tick=nil
    refresh_regular_tracking()
  elseif event.setting=='ifw-accumulator-loss-minutes' then
    storage.loss_minutes=settings.global['ifw-accumulator-loss-minutes'].value
    for _,r in pairs(storage.losses) do r.loss_tick=game.tick end
  elseif event.setting=='ifw-range-color' then
    local p=game.get_player(event.player_index)
    if p then
      local old=storage.ranges and storage.ranges[p.index]
      if old and old.valid then old.destroy(); storage.ranges[p.index]=nil end
      local e=p.selected
      if e and e.valid then
        local name=e.type=='entity-ghost' and e.ghost_name or e.name
        local tier=shared.identify(name)
        if tier then
          local half=1.5+shared.tiers[tier].radius
          storage.ranges[p.index]=rendering.draw_rectangle({color=selected_range_color(p),width=1,filled=false,left_top={entity=e,offset={-half,-half}},right_bottom={entity=e,offset={half,half}},surface=e.surface,players={p}})
        end
      end
    end
  end
end)
script.on_event(defines.events.on_gui_opened,function(event) local p=game.get_player(event.player_index); if p then refresh_gui(p,true) end end)
script.on_event(defines.events.on_gui_closed,function(event)
  local p=game.get_player(event.player_index); if p then local panel=p.gui.relative['ifw-panel']; if panel then panel.destroy() end end
  storage.gui[event.player_index]=nil
end)
script.on_event(defines.events.on_selected_entity_changed,function(event)
  local p=game.get_player(event.player_index); if not p then return end
  storage.ranges=storage.ranges or {}
  local old=storage.ranges[p.index]
  if old and old.valid then old.destroy() end
  storage.ranges[p.index]=nil
  local e=p.selected; if not e or not e.valid then return end
  if e.type~='entity-ghost' and e.type~='accumulator' then return end
  local name=e.type=='entity-ghost' and e.ghost_name or e.name
  local tier=shared.identify(name); if not tier then return end
  local half=1.5+shared.tiers[tier].radius
  storage.ranges[p.index]=rendering.draw_rectangle({color=selected_range_color(p),width=1,
    filled=false,left_top={entity=e,offset={-half,-half}},right_bottom={entity=e,offset={half,half}},
    surface=e.surface,players={p}})
end)
script.on_event(defines.events.on_gui_selection_state_changed,function(event)
  local el=event.element; if not el or not el.valid or el.name~='ifw-mode' then return end
  local p=game.get_player(event.player_index); local e=p and p.opened
  local r=e and e.valid and e.object_name=='LuaEntity' and e.unit_number and storage.flywheels[e.unit_number]
  if r then set_mode(r,el.selected_index==3 and 'speed' or el.selected_index==2 and 'balanced' or 'capacity',p); refresh_gui(p) end
end)
script.on_event(defines.events.on_entity_settings_pasted,function(event)
  if not event.source.valid or not event.destination.valid then return end
  local a=storage.flywheels[event.source.unit_number]; local b=storage.flywheels[event.destination.unit_number]
  if a and b and a.tier==4 and b.tier==4 then set_mode(b,a.mode) end
end)
script.on_event(defines.events.on_player_setup_blueprint,function(event)
  local p=game.get_player(event.player_index); local stack=event.record or event.stack or (p and p.blueprint_to_setup)
  if not stack then return end
  if stack.object_name=='LuaItemStack' then
    if not stack.valid_for_read then return end
  elseif not stack.valid or not stack.valid_for_write then return end
  if stack.type~='blueprint' then return end
  local entities=stack.get_blueprint_entities(); if not entities then return end
  local changed=false
  for _,entry in ipairs(entities) do
    local tier,mode=shared.identify(entry.name)
    if tier then entry.name=shared.tiers[tier].name; if tier==4 then entry.tags=entry.tags or {}; entry.tags.ifw_mode=mode end; changed=true end
  end
  if changed then stack.set_blueprint_entities(entities) end
end)
remote.add_interface('industrial-flywheels',{
  get_status=function(unit)
    local r=storage.flywheels[unit]; if not r or not r.entity.valid then return nil end
    local power=actual_power(r.entity)
    return {unit=r.entity.unit_number,tier=r.tier,mode=r.mode,banks=#r.banks,capacity=r.entity.electric_buffer_size,
      energy=r.entity.energy,power=power,self_discharge_watts=storage.losses_enabled and loss.rate(r.entity,shared.tiers[r.tier].loss_minutes,true) or 0,remaining_seconds=storage.losses_enabled and r.entity.energy/loss.rate(r.entity,shared.tiers[r.tier].loss_minutes,true) or nil,alarm=false,pending_banks=r.pending_banks,self_discharge=storage.losses_enabled,quality_loss_multiplier=loss.quality_multiplier(r.entity.quality)}
  end,
  set_mode=function(unit,mode)
    local r=storage.flywheels[unit]; if not r or not r.entity.valid then return false,'missing-entity' end
    return set_mode(r,mode)
  end
})

commands.add_command('ifw-check', 'Inspect selected flywheel or capacitor and current surface', function(ev)
 local p=game.get_player(ev.player_index)
 if not p then return end
 local e=p.selected
 if not e or not e.valid or (not shared.identify(e.name) and e.name~=shared.capacitor_name) then p.print('Select a flywheel or capacitor first.');return end
 local line='IFW: '..e.name..' / surface='..e.surface.name..' / heating_energy='..tostring(e.prototype.heating_energy)..' J/tick / freezable='..tostring(e.is_freezable)..' / frozen='..tostring(e.frozen)..' / energy='..tostring(e.energy)..' / capacity='..tostring(e.electric_buffer_size)
 local r=storage.flywheels[e.unit_number] or storage.capacitors[e.unit_number]
 if r then
  line=line..' / self-discharge='..tostring(loss_enabled())..' / animations='..tostring(settings.global['ifw-animate-rotors'].value)
    ..' / rotor='..tostring(r.animation~=nil and r.animation.valid==true)..' / detail='..tostring(r.detail_animation~=nil and r.detail_animation.valid==true)
    ..' / glow='..tostring(r.power_glow_name or 'off')
 end
 p.print(line);log(line)
end)

commands.add_command('ifw-performance','Inspect flywheel runtime scheduler',function(ev)
 local p=game.get_player(ev.player_index); if not p then return end
 local fw,cap=0,0
 for _ in pairs(storage.flywheels) do fw=fw+1 end
 for _ in pairs(storage.capacitors) do cap=cap+1 end
 local line='IFW build='..shared.build..' / flywheels='..fw..' / capacitors='..cap..' / fast='..storage.fast_count..' / ordinary losses='..storage.loss_count..' / interval='..update_interval()..' ticks / self-discharge='..tostring(loss_enabled())..' / cached-loss='..tostring(storage.losses_enabled)..' / animations='..tostring(settings.global['ifw-animate-rotors'].value)..' / cached-animation='..tostring(storage.animate_rotors)
 local n=0
 for _,o in pairs(rendering.get_all_objects(script.mod_name)) do if o.valid and o.type=='animation' then n=n+1 end end
 line=line..' / active-render-animations='..n..' / own-loss-J='..string.format('%.0f',storage.own_loss_joules or 0)..' / tick='..game.tick
 p.print(line);log(line)
 local native='IFW native events='..tostring(storage.ifw_setting_events or 0)..' / last='..(storage.ifw_last_setting_event or 'none')
 p.print(native);log(native)
end)

commands.add_command('ifw-resync','Reapply the current map settings and clear stale IFW animations',function(ev)
 local p=game.get_player(ev.player_index)
 if not p or not p.admin then return end
 sync_device_settings(true)
 p.print('IFW '..shared.build..': settings reapplied. Use /ifw-performance for verification.')
end)
