extends Skill
## EXAMPLE - ADVANCED (manual) skill. Default key: adv_1 (Q) if it is the unit's first ADVANCED skill.
## Buffs allies nearby and gives the caster a shield.

func _init() -> void:
	skill_name = "Rally Cry"
	description = "Allies within 6m gain +20% damage and +15% attack speed for 8s. Caster gains a 15% max HP shield."
	type = SkillType.ADVANCED
	cooldown_seconds = 20.0
	start_ready = true
	target_mode = TargetMode.ALLIES_IN_RADIUS
	auto_requires_combat = true   # when auto-skills are on, only cast while fighting
	radius = 6.0

func _execute(targets: Array) -> void:
	for ally in targets:
		ally.apply_buff(&"rally_cry", {"damage_pct": 0.20, "attack_speed_pct": 0.15}, 8.0, unit)
	unit.add_shield(int(unit.max_health * 0.15))
