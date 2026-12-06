extends Skill
## EXAMPLE form skill: only exists in the "frost" form.

func _init() -> void:
	skill_name = "Frost Lance"
	description = "300% ATK magic damage to one enemy and slows it 40% for 4s."
	type = SkillType.ADVANCED
	form_id = &"frost"
	cooldown_seconds = 6.0
	target_mode = TargetMode.ENEMIES_IN_ATTACK_RANGE
	max_targets = 1
	auto_requires_combat = true

func _execute(targets: Array) -> void:
	for t in targets:
		damage(t, 3.0, UnitData.DamageType.MAGICAL)
		t.apply_buff(&"frost_lance", {"speed_pct": -0.4}, 4.0, unit)
