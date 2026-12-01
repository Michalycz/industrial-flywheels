local function unlocks(technology, recipe_name)
  if technology.enabled == false then return false end
  for _, effect in ipairs(technology.effects or {}) do
    if effect.type == "unlock-recipe" and effect.recipe == recipe_name then
      return true
    end
  end
  return false
end

local function unlock_technology(recipe_name, preferred)
  local recipe = data.raw.recipe[recipe_name]
  if not recipe then return nil, false end

  local technologies = data.raw.technology
  if technologies[preferred] and unlocks(technologies[preferred], recipe_name) then
    return preferred, true
  end

  local names = {}
  for name, technology in pairs(technologies) do
    if unlocks(technology, recipe_name) then names[#names + 1] = name end
  end
  table.sort(names)
  if names[1] then return names[1], true end
  return nil, recipe.enabled ~= false
end

local function add_prerequisite(list, name)
  if not name then return end
  for _, existing in ipairs(list) do
    if existing == name then return end
  end
  list[#list + 1] = name
end

return function(recipes, prerequisites)
  if not mods["aai-industry"] then return end
  if not data.raw.item["electric-motor"] then
    log("Industrial Flywheels: AAI small motor missing, keeping standard recipes")
    return
  end

  local small_motor_tech, small_motor_available = unlock_technology("electric-motor", "electricity")
  local big_motor_tech, big_motor_available = unlock_technology("electric-engine-unit", "electric-engine")
  if not small_motor_available or not big_motor_available then
    log("Industrial Flywheels: AAI motor recipes have no available unlock, keeping standard recipes")
    return
  end

  for _, ingredient in ipairs(recipes[1]) do
    if ingredient[1] == "electric-engine-unit" then
      ingredient[1] = "electric-motor"
      ingredient[2] = ingredient[2] * 2
    end
  end

  for index = #prerequisites[1], 1, -1 do
    if prerequisites[1][index] == "electric-engine" then
      table.remove(prerequisites[1], index)
    end
  end
  add_prerequisite(prerequisites[1], small_motor_tech)
  add_prerequisite(prerequisites[1], "chemical-science-pack")
  add_prerequisite(prerequisites[2], big_motor_tech)

  log("Industrial Flywheels: AAI integration enabled, mechanical = 8 small motors, vacuum = 8 big motors")
end
