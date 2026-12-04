class_name Passive
extends Node
## Optional base class for passives. Your old passives (a Node with `var unit` and
## `apply_bonus(unit)`) keep working untouched. Extend THIS instead when a passive
## needs to react to events: basic attacks, skills, hits, kills, stacks...
##
## If you override _ready() in a subclass, call super() first.

var unit: Unit   # set by Unit.load_passives() before add_child, same as before

func _ready() -> void:
	if unit == null:
		return
	unit.basic_attacked.connect(_on_basic_attack)
	unit.skill_cast.connect(_on_skill_cast)
	unit.hit_dealt.connect(_on_hit_dealt)
	unit.damage_taken.connect(_on_damage_taken)
	unit.enemy_killed.connect(_on_enemy_killed)
	unit.stacks_changed.connect(_on_stacks_changed)
	unit.died.connect(_on_unit_died)
	_on_equipped()

## Polled every 0.25s and instantly whenever buffs/stacks change. The unit's bonuses are
## reset first, so ADD to them here (u.damage_bonus += 5, u.attack_speed_pct_bonus += 0.15 ...).
func apply_bonus(_u: Unit) -> void:
	pass

func _on_equipped() -> void:
	pass

## The unit's BASIC skill fired (targets = who it hit).
func _on_basic_attack(_targets: Array) -> void:
	pass

## ANY skill fired (basic, auto, advanced, ending). Check skill.type / skill.skill_name.
func _on_skill_cast(_skill: Skill, _targets: Array) -> void:
	pass

## One hit landed. source = the Skill that caused it (null for non-skill damage).
func _on_hit_dealt(_target: Node, _amount: int, _source: Skill) -> void:
	pass

func _on_damage_taken(_amount: int, _attacker: Node) -> void:
	pass

func _on_enemy_killed(_victim: Node) -> void:
	pass

## Fires whenever the stack COUNT of any id changes (including expiry/consume).
func _on_stacks_changed(_id: StringName, _count: int) -> void:
	pass

func _on_unit_died(_u: Unit) -> void:
	pass
