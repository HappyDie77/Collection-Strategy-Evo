extends Passive
## EXAMPLE passive that works WITH skills.
##  - every basic attack gives 1 "overdrive" stack (max 5, refreshed for 6s)
##  - at max stacks: +15% attack speed PER stack
##  - the moment the stacks reach max: a small shield (the "if x stacks, do this" part)
## skill_whirlwind.gd reads the same stacks for bonus damage.

const ID := &"overdrive"
@export var max_stacks: int = 5
@export var stack_duration: float = 6.0
@export var attack_speed_per_stack: float = 0.15
@export var shield_on_max: float = 0.10   # fraction of max HP

func _on_basic_attack(_targets: Array) -> void:
	unit.add_stacks(ID, 1, max_stacks, stack_duration)

func _on_stacks_changed(id: StringName, count: int) -> void:
	if id == ID and count >= max_stacks:
		unit.add_shield(int(unit.max_health * shield_on_max))

func apply_bonus(u: Unit) -> void:
	var stacks := u.get_stacks(ID)
	if stacks >= max_stacks:
		u.attack_speed_pct_bonus += attack_speed_per_stack * stacks
