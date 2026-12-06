extends ChoiceSkill
## EXAMPLE of a STANCE / FORM switcher built from a ChoiceSkill.
##   - it belongs to NO form (form_id = ""), so it is always in slot 1 and you can always switch again
##   - every option calls unit.set_form(...)
##   - skills/passives with a matching form_id appear and disappear by themselves, and the key slots
##     (1-4) and your HUD buttons follow, because they only ever show the CURRENT form's skills.
## Pair it with skill_flame_burst.gd (form "flame") and skill_frost_lance.gd (form "frost").
## Give the unit's normal skills form_id = &"base" if you want them to be REPLACED while in a stance.

func _init() -> void:
	super()                      # runs ChoiceSkill._init (needs_target = false ...)
	skill_name = "Stance"
	description = "Change stance. Each stance has its own skills."
	type = SkillType.ADVANCED
	cooldown_seconds = 8.0
	offer_count = 0                 # show every stance we can switch to

func _build_pool() -> Array:
	var pool: Array = []
	var f := unit.current_form
	pool.append(SkillOption.make(&"flame", "Flame Stance", "+25% damage. Skills: Flame Burst.", 0, f != &"flame", "Already active"))
	pool.append(SkillOption.make(&"frost", "Frost Stance", "Ranged, 20% less damage taken. Skills: Frost Lance.", 0, f != &"frost", "Already active"))
	pool.append(SkillOption.make(&"base", "Base Stance", "Back to normal.", 0, f != &"base", "Already active"))
	return pool

func _execute_option(option: SkillOption, _targets: Array) -> void:
	match option.id:
		&"flame":
			unit.set_form(&"flame", {"mods": {"damage_pct": 0.25}})
		&"frost":
			# "stats" can change ranges and class: the unit becomes a RANGED unit while in this form
			unit.set_form(&"frost", {
				"mods": {"damage_taken_pct": -0.20},
				"stats": {"unit_class": "Ranged", "ranged_range": 8.0, "attack_range": 6.0},
			})
		&"base":
			unit.set_form(&"base")
