for tier=1,4 do
 data:extend({{
  type="simple-entity-with-owner", name="ifw-sound-emitter-"..tier,
  icon="__industrial-flywheels__/graphics/icons/flywheel-"..tier..".png",icon_size=128,
  flags={"not-on-map","not-blueprintable","not-deconstructable","not-repairable","not-flammable","hide-alt-info"},
  hidden=true,hidden_in_factoriopedia=true,selectable_in_game=false,allow_copy_paste=false,
  collision_mask={layers={}},collision_box={{0,0},{0,0}},selection_box={{0,0},{0,0}},
  max_health=1,is_military_target=false,
  picture={filename="__core__/graphics/empty.png",width=1,height=1},
  working_sound={sound={filename="__industrial-flywheels__/sound/tier-"..tier..".ogg",volume=.30,audible_distance_modifier=.65},
    max_sounds_per_prototype=2,fade_in_ticks=8,fade_out_ticks=12,use_doppler_shift=false}
 }})
end
