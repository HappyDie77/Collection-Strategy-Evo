class_name AbilitySecondWind
extends DirectorAbility
## EXAMPLE unique UNIT ability: select a friendly unit, press the key.

@export var heal_percent: float = 0.35
@export var shield_percent: float = 0.15

func _init() -> void:
	ability_name = "Second Wind"
	description = "Heals the selected unit for 35% max HP and grants a 15% max HP shield."
	kind = Kind.UNIT
	affects = Affects.ALLIES
	cooldown = 45.0
	max_uses = 3

func on_cast_unit(unit: Unit) -> void:
	unit.heal(int(unit.max_health * heal_percent))
	unit.add_shield(int(unit.max_health * shield_percent))
