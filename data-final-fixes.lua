local shared = require("shared")
local cap=data.raw.accumulator[shared.capacitor_name]
if cap then cap.heating_energy=mods["space-age"] and "0W" or nil end
for name, entity in pairs(data.raw.accumulator) do
  local index = shared.identify(name)
  if index then
    entity.heating_energy=mods["space-age"] and "0W" or nil
    local base = data.raw.accumulator[shared.tiers[index].name]
    if name ~= base.name then
      entity.collision_mask = table.deepcopy(base.collision_mask)
      entity.collision_box = table.deepcopy(base.collision_box)
      entity.fast_replaceable_group = base.fast_replaceable_group
      entity.next_upgrade = nil
    elseif entity.next_upgrade then
      local target_entity = data.raw.accumulator[entity.next_upgrade]
      local function equal(a, b)
        if type(a) ~= type(b) then return false end
        if type(a) ~= "table" then return a == b end
        for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
        for k in pairs(b) do if a[k] == nil then return false end end
        return true
      end
      if not target_entity or not equal(entity.collision_mask, target_entity.collision_mask)
        or not equal(entity.collision_box, target_entity.collision_box)
        or entity.fast_replaceable_group ~= target_entity.fast_replaceable_group then
        entity.next_upgrade = nil
      end
    end
  end
end
local target = data.raw.technology["ifw-flywheel-4"]
if not target then
  require("prototypes.factoriopedia-scenes").apply("aquilo")
  return
end
local branch = "aquilo"
local roots = {"cryogenic-science-pack"}
local packs = {}
if mods["cabodle-planet"] and data.raw.technology["planet-discovery-cabodle"] then
  branch = "cabodle"
  roots = {"planet-discovery-cabodle"}
  packs = {"cabodle-science-pack","magnetic-science-pack","geothermal-science-pack","atmospheric-science-pack"}
elseif mods.secretas and (data.raw.technology["planet-discovery-secretas"] or data.raw.technology["planet-discovery-frozeta"]) then
  branch = "secretas"
  roots = {"planet-discovery-secretas", "planet-discovery-frozeta"}
  packs = {"golden-science-pack"}
end
local technologies = data.raw.technology
local children={}
for name,technology in pairs(technologies) do
  for _,parent in ipairs(technology.prerequisites or {}) do
    children[parent]=children[parent] or {}
    children[parent][#children[parent]+1]=name
  end
end
local function reachable(seeds)
  local seen,queue={},{}
  for _,name in ipairs(seeds) do if technologies[name] and not seen[name] then seen[name]=true;queue[#queue+1]=name end end
  local i=1
  while i<=#queue do
    for _,name in ipairs(children[queue[i]] or {}) do
      if not seen[name] then seen[name]=true;queue[#queue+1]=name end
    end
    i=i+1
  end
  return seen
end
local downstream=reachable({target.name})
local progression=reachable(roots)
local required={['ifw-flywheel-3']=true}
for name in pairs(progression) do
  local technology=technologies[name]
  if not name:match('^ifw%-') and not downstream[name] and technology.enabled~=false and not technology.hidden and technology.max_level~='infinite' then required[name]=true end
end
local ordered = {}
for name in pairs(required) do ordered[#ordered+1]=name end
table.sort(ordered)
target.prerequisites = ordered
target.localised_description = {"technology-description.ifw-flywheel-4-" .. branch}
local used = {}
for _, ingredient in ipairs(target.unit.ingredients) do used[ingredient[1]]=true end
for _, name in ipairs(packs) do
  if (data.raw.item[name] or data.raw.tool[name]) and not used[name] then target.unit.ingredients[#target.unit.ingredients+1]={name,1} end
end
log("Industrial Flywheels 4: " .. branch .. ", " .. #ordered .. " finite prerequisites")

require("prototypes.factoriopedia-scenes").apply(branch)
