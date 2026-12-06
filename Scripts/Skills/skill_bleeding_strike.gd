
extends Skill

const BLEED_ID := &"bleeding_strike"

# Tracks the time until the next bleed tick for each target.
var _bleed_timers: Dictionary = {}


func _init() -> void:
	skill_name = "Bleeding Strike"
	description = "Deals damage and applies Bleed."
	type = SkillType.ADVANCED
	cooldown_seconds = 5.0
	target_mode = TargetMode.CURRENT_TARGET


func _execute(targets: Array) -> void:
	for target in targets:

		if not (target is Unit):
			continue

		# Initial hit.
		damage(target, 1.0)

		# Add one Bleed stack.
		# Maximum 5 stacks, with a 5-second expiry timer.
		target.add_stacks(BLEED_ID, 1, 5, 5.0)

		# Start or refresh the damage tick timer.
		_bleed_timers[target] = 1.0


func _physics_process(delta: float) -> void:
	# IMPORTANT: Keep the original Skill cooldown system working.
	super._physics_process(delta)

	for target_ref in _bleed_timers.keys():

		if not is_instance_valid(target_ref):
			_bleed_timers.erase(target_ref)
			continue

		var target := target_ref as Unit

		if target == null or not target.is_alive():
			_bleed_timers.erase(target_ref)
			continue

		var timer := float(_bleed_timers[target_ref]) - delta

		if timer > 0.0:
			_bleed_timers[target_ref] = timer
			continue

		var stacks := target.get_stacks(BLEED_ID)

		if stacks <= 0:
			_bleed_timers.erase(target_ref)
			continue

		# Each Bleed stack deals 10% of the caster's attack damage.
		damage(
			target,
			0.10 * stacks,
			UnitData.DamageType.PHYSICAL
		)

		# Next damage tick in one second.
		_bleed_timers[target_ref] = 1.0
