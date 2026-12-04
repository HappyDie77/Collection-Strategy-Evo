extends Skill
## EXAMPLE - AUTO skill (3.0x attack cooldown). Hits everything around the caster.
## Reads the "overdrive" stacks made by passive_overdrive.gd: +10% damage per stack.

@export var atk_percent: float = 1.2
@export var bonus_per_overdrive_stack: float = 0.10

func _init() -> void:
	skill_name = "Whirlwind"
	description = "Spin and hit all nearby enemies for 120% ATK (+10% per Overdrive stack)."
	type = SkillType.AUTO
	cooldown_mult = 3.0
	start_ready = false          # starts on cooldown
	lockout_basic = 1.0          # replaces one basic attack
	target_mode = TargetMode.ENEMIES_IN_RADIUS
	radius = 2.5
	max_targets = -1

func _execute(targets: Array) -> void:
	var stacks := unit.get_stacks(&"overdrive")
	var mult := atk_percent * (1.0 + bonus_per_overdrive_stack * stacks)
	for t in targets:
		damage(t, mult)
