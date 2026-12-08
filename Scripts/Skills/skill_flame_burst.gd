extends Skill
## EXAMPLE form skill: only exists while the unit is in the "flame" form.

func _init() -> void:
	skill_name = "Flame Burst"
	icon = null
	description = "Explode for 250% ATK around you."
	type = SkillType.ADVANCED
	form_id = &"flame"              # <- this is the ONLY line that ties it to a form
	cooldown_seconds = 7.0
	target_mode = TargetMode.ENEMIES_IN_RADIUS
	radius = 3.5
	auto_requires_combat = true

func _execute(targets: Array) -> void:
	for t in targets:
		damage(t, 2.5)
