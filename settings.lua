data:extend({
  {type="string-setting", name="ifw-texture-resolution", setting_type="startup", default_value="original", allowed_values={"original","reduced"}, order="a-a"},
  {
    type = "bool-setting",
    name = "ifw-animate-rotors",
    setting_type = "runtime-global",
    default_value = true,
    order = "a"
  },
  {type="bool-setting", name="ifw-self-discharge", setting_type="runtime-global", default_value=false, order="b"},
  {type="bool-setting", name="ifw-regular-accumulator-discharge", setting_type="runtime-global", default_value=false, order="c"},
  {type="bool-setting", name="ifw-modded-accumulator-losses", setting_type="runtime-global", default_value=true, order="d"},
  {type="double-setting", name="ifw-accumulator-loss-minutes", setting_type="runtime-global", default_value=8, minimum_value=1, maximum_value=1440, order="e"},
  {type="string-setting", name="ifw-range-color", setting_type="runtime-per-user", default_value="blue", allowed_values={"blue","green","orange","yellow","red","magenta","cyan","white"}, order="f"}
})
