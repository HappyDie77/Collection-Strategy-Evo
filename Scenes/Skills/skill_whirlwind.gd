extends Skill
## EXAMPLE - AUTO skill (3.0x attack cooldown). Hits everything around the caster.
## Reads the "overdrive" stacks made by passive_overdrive.gd: +10% damage per stack.
const ICON = preload("uid://by3gy6u040unq")

@export var atk_percent: float = 1.2
@export var bonus_per_overdrive_stack: float = 0.10

func _init() -> void:
	skill_name = "Whirlwind"
	description = "Spin and hit all nearby enemies for 120% ATK (+10% per Overdrive stack)."
	icon = ICON
	type = SkillType.AUTO
	cooldown_mult = 3.0
	start_ready = false          # starts on cooldown
	lockout_basic = 1.0          # replaces one basic attack
	target_mode = TargetMode.ENEMIES_IN_RADIUS
	radius = 3.5
	max_targets = 2

func _execute(targets: Array) -> void:
	var stacks := unit.get_stacks(&"overdrive")
	var mult := atk_percent * (1.0 + bonus_per_overdrive_stack * stacks)
	# synergy with the Spell Bank option "Empower Whirlwind": spend the stack for double damage
	if unit.consume_stacks(&"empower_next", 1) > 0:
		mult *= 2.0
	for t in targets:
		damage(t, mult)
	print("hit")
