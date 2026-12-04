class_name AbilityBlightField
extends DirectorAbility
## EXAMPLE unique ZONE ability that ONLY affects enemies: damage over time + slow.
## Create it in the editor: FileSystem > New Resource > AbilityBlightField, add to the loadout.

@export var dps_percent_max_hp: float = 0.03   # 3% of the victim's max HP per second
@export var slow: float = -0.30

func _init() -> void:
	ability_name = "Blight Field"
	description = "Enemies standing in the field lose 3% max HP per second and are 30% slower."
	kind = Kind.ZONE
	affects = Affects.ENEMIES
	cooldown = 30.0
	radius = 4.0
	zone_duration = 10.0
	tick_interval = 0.5
	zone_color = Color(0.5, 0.9, 0.2, 0.35)

func on_zone_tick(_zone: DirectorZone, units: Array, tick: float) -> void:
	for u in units:
		var dmg := maxi(int(u.max_health * dps_percent_max_hp * tick), 1)
		u.take_damage(dmg, UnitData.DamageType.TRUE, null)
		u.apply_buff(buff_id(), {"speed_pct": slow}, tick * 2.5)
