extends Passive
## Your old Rage passive, converted to the new hooks. What changed:
##  - NO _ready() override and no unit.attacked.connect(...): the Passive base class connects the
##    events for you, you just write the _on_... function you care about.
##  - _on_basic_attack fires once per BASIC attack swing (not per skill, not per target).
##    Want a stack per hit instead (every skill, every target)?  use _on_hit_dealt(target, amount, source).
##    Want a stack for any skill cast?  use _on_skill_cast(skill, targets).
## If you DO override _ready() in a passive, start it with `super()` or none of the _on_ events connect.

@export var damage_per_stack: int = 2
@export var max_stacks: float = 8.0
@export var decay_time: float = 5.0
@export var decay_rate: float = 0.8

var current_stacks: float = 0.0
var time_since_last_attack: float = 0.0

func _on_basic_attack(_targets: Array) -> void:
	current_stacks = minf(current_stacks + 1.0, max_stacks)
	time_since_last_attack = 0.0
	unit.update_bonuses()          # apply the new damage right away instead of within 0.25s

func _process(delta: float) -> void:
	if not unit:
		return
	time_since_last_attack += delta
	if time_since_last_attack >= decay_time and current_stacks > 0.0:
		current_stacks = maxf(0.0, current_stacks - decay_rate * delta)

func apply_bonus(u: Unit) -> void:
	u.damage_bonus += int(current_stacks * damage_per_stack)
