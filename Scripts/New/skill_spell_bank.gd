extends ChoiceSkill
## EXAMPLE "bank" skill (a ChoiceSkill).
##  - The bank is the unit's "arcana" stacks: +1 per basic attack, max 6.
##  - Pressing the skill key opens a menu; every option costs arcana.
##  - SYNERGY: "Empower Whirlwind" only exists in the menu if this unit also has a Whirlwind
##    skill, and it works by leaving a stack that Whirlwind reads (see skill_whirlwind.gd).
##  - offer_count = 4 makes it a mini draft: when 5 options exist you are shown a random 4.
## Put it in UnitData.skills next to skill_whirlwind.gd to see the synergy option appear.

const ARCANA := &"arcana"

func _init() -> void:
	skill_name = "Spell Bank"
	description = "Gain 1 Arcana per basic attack (max 6). Spend it on the spell you choose."
	type = SkillType.ADVANCED
	cooldown_seconds = 6.0
	bank_id = ARCANA
	offer_count = 4
	auto_requires_combat = true

func _on_equipped() -> void:
	unit.basic_attacked.connect(func(_t): unit.add_stacks(ARCANA, 1, 6))

func _pick_enemy() -> Node:
	if unit.has_forced_target():
		return unit.forced_target
	var pool := unit.get_attack_pool()
	return null if pool.is_empty() else pool[0]

func _build_pool() -> Array:
	var pool: Array = []
	var has_target := _pick_enemy() != null
	var foes_close := not unit.get_enemies_in_radius(unit.global_position, 4.0).is_empty()

	pool.append(SkillOption.make(&"firebolt", "Firebolt", "250% ATK magic damage to your target.", 1, has_target, "No target in reach"))
	pool.append(SkillOption.make(&"frost_nova", "Frost Nova", "140% ATK to enemies within 4m, slowed 40% for 4s.", 2, foes_close, "No enemies nearby"))
	pool.append(SkillOption.make(&"mending", "Mending Light", "Heal the most wounded ally for 30% of YOUR max HP.", 2))
	pool.append(SkillOption.make(&"surge", "Arcane Surge", "+30% damage and +20% attack speed for 8s.", 4))
	# synergy option: only offered when the unit owns a Whirlwind skill
	if unit.find_skill("Whirlwind") != null:
		pool.append(SkillOption.make(&"empower", "Empower Whirlwind", "Your next Whirlwind deals +100% damage.", 1))
	return pool

func _execute_option(option: SkillOption, _targets: Array) -> void:
	match option.id:
		&"firebolt":
			var t := _pick_enemy()
			if t != null:
				damage(t, 2.5, UnitData.DamageType.MAGICAL)
		&"frost_nova":
			for e in unit.get_enemies_in_radius(unit.global_position, 4.0):
				damage(e, 1.4, UnitData.DamageType.MAGICAL)
				e.apply_buff(&"frost_nova", {"speed_pct": -0.4}, 4.0, unit)
		&"mending":
			var best: Node = null
			var best_ratio := 2.0
			for a in unit.get_allies_in_radius(unit.global_position, 8.0):
				var r := float(a.health) / float(maxi(a.max_health, 1))
				if r < best_ratio:
					best_ratio = r
					best = a
			if best != null:
				best.heal(int(unit.max_health * 0.30))
		&"surge":
			unit.apply_buff(&"arcane_surge", {"damage_pct": 0.30, "attack_speed_pct": 0.20}, 8.0, unit)
		&"empower":
			unit.add_stacks(&"empower_next", 1, 1, 15.0)
