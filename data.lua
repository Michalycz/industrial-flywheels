local shared = require("shared")
local graphics = require("graphics.generated")
local textures = require("graphics.texture-resolution")
local root = "__industrial-flywheels__/graphics/"
local has_space_age = mods["space-age"] ~= nil
local tier_count = has_space_age and 4 or 2

local recipes = {
  {{"steel-plate", 30}, {"iron-gear-wheel", 20}, {"electric-engine-unit", 4}, {"advanced-circuit", 10}},
  {{"ifw-flywheel-1", 1}, {"steel-plate", 40}, {"electric-engine-unit", 8}, {"low-density-structure", 20}, {"processing-unit", 10}},
  {{"ifw-flywheel-2", 1}, {"tungsten-plate", 100}, {"superconductor", 100}, {"supercapacitor", 50}, {"processing-unit", 50}, {"low-density-structure", 50}},
  {{"ifw-flywheel-3", 1}, {"quantum-processor", 100}, {"superconductor", 200}, {"supercapacitor", 200}, {"tungsten-plate", 200}, {"fusion-power-cell", 20}}
}
local sciences = {
  {"automation-science-pack", "logistic-science-pack", "chemical-science-pack"},
  {"automation-science-pack", "logistic-science-pack", "chemical-science-pack", "production-science-pack", "utility-science-pack"},
  {"automation-science-pack", "logistic-science-pack", "chemical-science-pack", "production-science-pack", "utility-science-pack", "space-science-pack", "metallurgic-science-pack", "electromagnetic-science-pack"},
  {"automation-science-pack", "logistic-science-pack", "chemical-science-pack", "production-science-pack", "utility-science-pack", "space-science-pack", "metallurgic-science-pack", "agricultural-science-pack", "electromagnetic-science-pack", "cryogenic-science-pack"}
}
local prerequisites = {
  {"electric-energy-accumulators", "electric-engine", "advanced-circuit"},
  {"ifw-flywheel-1", "production-science-pack", "utility-science-pack"},
  {"ifw-flywheel-2", "metallurgic-science-pack", "electromagnetic-science-pack", "space-science-pack"},
  {"ifw-flywheel-3", "cryogenic-science-pack", "fusion-reactor", "railgun"}
}
require("compatibility.aai-industry")(recipes, prerequisites)

local counts = {150, 500, 1500, 4000}
local research_times = {30, 45, 60, 60}

local function flywheel_rotor(index)
  local meta = graphics.rotors[index]
  local rotor = {
    filename = root .. "entity/flywheel-" .. index .. "-rotor.png",
    width = meta.width, height = meta.height, shift = meta.shift,
    frame_count = shared.frame_count, line_length = 8,
    animation_speed = 1, scale = shared.sprite_scale, allow_forced_downscale = true
  }
  local name = "ifw-rotor-" .. index
  return textures.apply({type = "animation", name = name, layers = {
    {filename = root .. "entity/flywheel-" .. index .. "-rotor-cavity.png",
     width = meta.width, height = meta.height, shift = meta.shift,
     frame_count = 1, repeat_count = shared.frame_count, scale = shared.sprite_scale, allow_forced_downscale = true},
    rotor
  }})
end

for index = 1, tier_count do
  local tier = shared.tiers[index]
  local entity = table.deepcopy(data.raw.accumulator.accumulator)
  entity.name = tier.name
  entity.localised_name = {"entity-name." .. tier.name}
  entity.localised_description = {"entity-description." .. tier.name}
  entity.factoriopedia_description = {"ifw-factoriopedia." .. tier.name}
  entity.factoriopedia_alternative = nil
  entity.icon = root .. "icons/flywheel-" .. index .. ".png"
  entity.icon_size = 128
  entity.icons = nil
  entity.minable = {mining_time = 0.5, result = tier.name}
  entity.max_health = tier.health
  entity.collision_box = {{-1.35, -1.35}, {1.35, 1.35}}
  entity.selection_box = {{-1.5, -1.5}, {1.5, 1.5}}
  entity.drawing_box_vertical_extension = 0.75
  entity.fast_replaceable_group = "industrial-flywheels"
  entity.next_upgrade = index < tier_count and shared.tiers[index + 1].name or nil
  entity.water_reflection = nil
  entity.working_sound = nil
  entity.energy_source.buffer_capacity = tier.capacity
  entity.energy_source.input_flow_limit = tier.power
  entity.energy_source.output_flow_limit = tier.power
  entity.energy_source.usage_priority = "tertiary"
  entity.heating_energy = has_space_age and "0W" or nil
  if index == 4 then
    entity.energy_source.buffer_capacity = "15000MJ"
    entity.energy_source.output_flow_limit = "15MW"
  end
  entity.chargable_graphics = {
    picture = {
      layers = {
        {filename = root .. "entity/flywheel-" .. index .. "-idle.png", width = shared.sprite_size, height = shared.sprite_size, scale = shared.sprite_scale, allow_forced_downscale = true},
        {filename = root .. "entity/flywheel-" .. index .. "-shadow.png", width = shared.sprite_size, height = shared.sprite_size, scale = shared.sprite_scale, draw_as_shadow = true, allow_forced_downscale = true}
      }
    }
  }

  textures.apply(entity.chargable_graphics.picture)

  local ingredients = {}
  for _, ingredient in ipairs(recipes[index]) do
    ingredients[#ingredients + 1] = {type = "item", name = ingredient[1], amount = ingredient[2]}
  end
  local science_ingredients = {}
  for _, name in ipairs(sciences[index]) do
    science_ingredients[#science_ingredients + 1] = {name, 1}
  end

  data:extend({
    entity,
    {
      type = "item", name = tier.name,
      localised_name = {"item-name." .. tier.name},
      localised_description = {"entity-description." .. tier.name},
      icon = entity.icon, icon_size = 128,
      subgroup = "energy", order = "e[accumulator]-b[industrial-flywheels]-" .. index,
      place_result = tier.name, stack_size = 20, weight = tier.weight * kg
    },
    {
      type = "recipe", name = tier.name, enabled = false,
      localised_name = {"item-name." .. tier.name},
      localised_description = {"entity-description." .. tier.name},
      energy_required = index * 15,
      ingredients = ingredients,
      results = {{type = "item", name = tier.name, amount = 1}},
      allow_productivity = false,
      auto_recycle = true
    },
    {
      type = "technology", name = tier.name,
      localised_name = {"technology-name." .. tier.name},
      localised_description = {"technology-description." .. tier.name},
      icon = root .. "technology/flywheel-" .. index .. ".png", icon_size = 256,
      prerequisites = prerequisites[index],
      effects = {{type = "unlock-recipe", recipe = tier.name}},
      unit = {count = counts[index], ingredients = science_ingredients, time = research_times[index]},
      order = "c-e-z[industrial-flywheels]-" .. index
    },
    flywheel_rotor(index)
  })
end

for index = 1, tier_count do
  local modes = index == 4 and {"capacity", "balanced", "speed"} or {"standard"}
  for _, mode in ipairs(modes) do
    for banks = 0, shared.max_banks do
      local name = shared.variant_name(index, mode, banks)
      if name ~= shared.tiers[index].name then
        local entity = table.deepcopy(data.raw.accumulator[shared.tiers[index].name])
        entity.name = name
        entity.hidden = false
        entity.hidden_in_factoriopedia = true
        entity.factoriopedia_alternative = shared.tiers[index].name
        entity.placeable_by = {item=shared.tiers[index].name, count=1}
        local capacity, output, input = shared.parameters(index, mode, banks)
        entity.energy_source.buffer_capacity = string.format("%.6fJ", capacity)
        entity.energy_source.output_flow_limit = string.format("%.18fW", output)
        entity.energy_source.input_flow_limit = string.format("%.6fW", input)
        data:extend({entity})
      end
    end
  end
end

local capacitor = table.deepcopy(data.raw.accumulator.accumulator)
capacitor.name = shared.capacitor_name
capacitor.localised_name = {"entity-name.ifw-capacitor-block"}
capacitor.localised_description = {"entity-description.ifw-capacitor-block"}
capacitor.factoriopedia_description = {"ifw-factoriopedia.ifw-capacitor-block"}
capacitor.factoriopedia_alternative = nil
capacitor.icon, capacitor.icon_size, capacitor.icons = root .. "icons/capacitor-block.png", 128, nil
capacitor.minable = {mining_time=.4, result=shared.capacitor_name}
capacitor.max_health = 400
capacitor.collision_box = {{-.9,-.9},{.9,.9}}
capacitor.selection_box = {{-1,-1},{1,1}}
capacitor.drawing_box_vertical_extension = 1.2
capacitor.next_upgrade, capacitor.fast_replaceable_group, capacitor.water_reflection = nil, "ifw-capacitor-block", nil
capacitor.energy_source.buffer_capacity = "50MJ"
capacitor.energy_source.input_flow_limit = "4MW"
capacitor.energy_source.output_flow_limit = "0W"
capacitor.energy_source.usage_priority = "tertiary"
capacitor.heating_energy = has_space_age and "0W" or nil
capacitor.chargable_graphics = {
  picture = {layers={
    {filename=root.."entity/capacitor-block-idle.png", width=640, height=640, scale=.25, allow_forced_downscale=true},
    {filename=root.."entity/capacitor-block-shadow.png", width=640, height=640, scale=.25, draw_as_shadow=true, allow_forced_downscale=true}}}
}
textures.apply(capacitor.chargable_graphics.picture)
data:extend({capacitor,
  {type="item", name=shared.capacitor_name, localised_name={"item-name.ifw-capacitor-block"},
    localised_description={"entity-description.ifw-capacitor-block"}, icon=capacitor.icon, icon_size=128,
    subgroup="energy", order="e[accumulator]-c[ifw-capacitor]", place_result=shared.capacitor_name,
    stack_size=50, weight=100*kg},
  {type="recipe", name=shared.capacitor_name, enabled=false, energy_required=10,
    localised_description={"entity-description.ifw-capacitor-block"},
    ingredients={{type="item",name="steel-plate",amount=15},{type="item",name="battery",amount=20},
      {type="item",name="advanced-circuit",amount=10},{type="item",name="copper-plate",amount=20}},
    results={{type="item",name=shared.capacitor_name,amount=1}}, allow_productivity=false, auto_recycle=true}
})
table.insert(data.raw.technology["ifw-flywheel-1"].effects, {type="unlock-recipe",recipe=shared.capacitor_name})

require("prototypes.safety")

require('prototypes.power-glow')

require("prototypes.sounds")
