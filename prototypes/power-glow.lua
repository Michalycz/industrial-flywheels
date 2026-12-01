local graphics = require("graphics.generated")
local shared = require("shared")
local textures = require("graphics.texture-resolution")
local function extend(list) for _,s in ipairs(list) do textures.apply(s) end; data:extend(list) end

for tier=1,4 do
 extend({{type='sprite',name='ifw-power-glow-'..tier,
  filename='__industrial-flywheels__/graphics/entity/flywheel-'..tier..'-power-glow.png',
  width=640,height=640,scale=.25,draw_as_glow=true,allow_forced_downscale=true}})
 local detail = graphics.details[tier]
 extend({{
  type = "animation",
  name = "ifw-detail-" .. tier,
  filename = "__industrial-flywheels__/graphics/entity/flywheel-" .. tier .. "-detail.png",
  width = detail.width, height = detail.height, shift = detail.shift,
  scale = shared.sprite_scale, frame_count = shared.frame_count, line_length = detail.line_length, allow_forced_downscale = true
 }})
end
local leds = require("graphics.capacitor-leds")
for stage=1,8 do
 extend({{type="animation", name="ifw-capacitor-leds-"..stage,
  filename="__industrial-flywheels__/graphics/entity/capacitor-block-leds-"..stage..".png",
  width=leds.width, height=leds.height, shift=leds.shift, scale=shared.sprite_scale,
  frame_count=shared.frame_count, line_length=8, draw_as_glow=true, allow_forced_downscale=true}})
end

local capacitor = graphics.capacitor
extend({{
 type = "animation",
 name = "ifw-capacitor-detail",
 filename = "__industrial-flywheels__/graphics/entity/capacitor-block-detail.png",
 width = capacitor.width, height = capacitor.height, shift = capacitor.shift,
 scale = shared.sprite_scale, frame_count = shared.frame_count, line_length = capacitor.line_length, allow_forced_downscale = true
}})


for stage=1,8 do
 extend({{type="sprite",name="ifw-capacitor-static-"..stage,
  filename="__industrial-flywheels__/graphics/entity/capacitor-block-static-"..stage..".png",
  width=leds.width,height=leds.height,shift=leds.shift,scale=shared.sprite_scale,draw_as_glow=true,allow_forced_downscale=true}})
end
for _,mode in ipairs({"balanced","speed"}) do
 extend({{type="sprite",name="ifw-power-glow-4-"..mode,
  filename="__industrial-flywheels__/graphics/entity/flywheel-4-power-glow-"..mode..".png",
  width=640,height=640,scale=.25,draw_as_glow=true,allow_forced_downscale=true}})
end
