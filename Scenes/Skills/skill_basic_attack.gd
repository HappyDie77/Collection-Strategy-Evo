class_name BasicAttackSkill
extends Skill
## The default basic attack. Used automatically when a unit has no BASIC skill of its own.
## Behaves exactly like the old _try_attack(): hits up to `attack_count` enemies in reach
## for 100% ATK. To give a unit a special basic attack (cone, pierce, on-hit effect...)
## make your own Skill with type = BASIC and put it in UnitData.skills.

func _init() -> void:
	skill_name = "Basic Attack"
	type = SkillType.BASIC
	cooldown_mult = 1.0
	cooldown_seconds = 0.0
	start_ready = true
	lockout_basic = 0.0
	target_mode = TargetMode.ENEMIES_IN_ATTACK_RANGE
	max_targets = -1

func _execute(targets: Array) -> void:
	for t in targets:
		damage(t, 1.0)
