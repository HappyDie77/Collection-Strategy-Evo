class_name SkillOption
extends RefCounted
## One entry in a ChoiceSkill menu (one "card"). Build them in ChoiceSkill._build_pool().

var id: StringName = &""
var label: String = ""
var icon: Texture2D
var description: String = ""
var cost: int = 0                 # paid from the skill's bank (see ChoiceSkill.bank_id)
var enabled: bool = true          # false = shown greyed out
var disabled_reason: String = ""  # tooltip / text for the greyed-out state

static func make(p_id: StringName, p_label: String, p_description: String = "", p_cost: int = 0, p_enabled: bool = true, p_reason: String = "", p_icon: Texture2D = null) -> SkillOption:
	var o := SkillOption.new()
	o.id = p_id
	o.label = p_label
	o.description = p_description
	o.cost = p_cost
	o.enabled = p_enabled
	o.disabled_reason = p_reason
	o.icon = p_icon
	return o
