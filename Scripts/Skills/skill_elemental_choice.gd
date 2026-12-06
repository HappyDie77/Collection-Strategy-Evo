
extends ChoiceSkill

func _init() -> void:
	skill_name = "Elemental Choice"
	description = "Choose between two magical abilities."
	type = SkillType.ADVANCED
	cooldown_seconds = 5.0
	auto_requires_combat = true


# Find the closest enemy the unit can attack.
func _pick_enemy() -> Node:
	var pool := unit.get_attack_pool()

	if pool.is_empty():
		return null

	return pool[0]


# Define the choices that appear in the menu.
func _build_pool() -> Array:
	var enemy := _pick_enemy()

	return [
		SkillOption.make(
			&"firebolt",
			"Firebolt",
			"Deal 200% magical damage to an enemy.",
			0,
			enemy != null,
            "No enemy in attack range"
		),

		SkillOption.make(
			&"arcane_ward",
			"Arcane Ward",
			"Take 25% less damage for 5 seconds.",
			0
		),
		SkillOption.make(
			&"arcane_beam",
			"Arcane Beam",
			"Charge up an arcane beam dealing 150% magical damage each second, for 5 seconds.",
			0,
			enemy != null,
            "No enemy in attack range"
		)
	]


# Perform the selected option.
func _execute_option(option: SkillOption, _targets: Array) -> void:

	match option.id:

		&"firebolt":
			var enemy := _pick_enemy()

			if enemy != null:
				damage(
					enemy,
					2.0,
					UnitData.DamageType.MAGICAL
				)

		&"arcane_ward":
			unit.apply_buff(
				&"arcane_ward",
				{"damage_taken_pct": -0.25},
				5.0,
				unit
			)

		&"arcane_beam":
			var enemy := _pick_enemy()

			if enemy != null:
				damage(
					enemy,
					2.0,
					UnitData.DamageType.MAGICAL
				)
