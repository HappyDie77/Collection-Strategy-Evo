extends Skill
## EXAMPLE - ENDING (manual) skill. Default key: end_1 (R).
## Gated by a condition: only usable below 50% HP (see _can_cast).

func _init() -> void:
	skill_name = "Final Stand"
	description = "Below 50% HP: take 50% less damage and deal +40% damage for 10s, plus a 30% max HP shield."
	type = SkillType.ENDING
	cooldown_seconds = 30.0
	start_ready = false
	target_mode = TargetMode.SELF
	auto_requires_combat = true   # when auto-skills are on, only cast while fighting
	needs_target = false

func _can_cast() -> bool:
	return unit.health < unit.max_health * 0.5

func _execute(_targets: Array) -> void:
	unit.apply_buff(&"final_stand", {"damage_taken_pct": -0.5, "damage_pct": 0.4}, 10.0, unit)
	unit.add_shield(int(unit.max_health * 0.30))
