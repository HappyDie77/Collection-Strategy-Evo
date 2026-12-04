class_name DirectorAbility
extends Resource
## One Director ability (part of the pre-run loadout). Two kinds:
##   ZONE : you place a circle on the map; units inside get the effect while they stand in it.
##   UNIT : you select one unit and press the key; that unit gets the effect.
## `affects` decides who it works on - ALLIES = your units, ENEMIES = enemy units only.
##
## Simple abilities need NO code: fill in buff_mods (see Unit.apply_buff for the keys).
## Unique abilities: make a script that `extends DirectorAbility` and override the virtuals.

enum Kind { ZONE, UNIT }
enum Affects { ALLIES, ENEMIES }

@export var ability_name: String = "Director Ability"
@export_multiline var description: String = ""
@export var kind: Kind = Kind.ZONE
@export var affects: Affects = Affects.ALLIES
@export var cooldown: float = 25.0
## -1 = unlimited uses per run.
@export var max_uses: int = -1

@export_group("Zone")
@export var radius: float = 4.0
@export var zone_duration: float = 12.0
## How often the zone re-checks who is inside and calls on_zone_tick.
@export var tick_interval: float = 0.5
@export var zone_color: Color = Color(0.3, 0.8, 1.0, 0.35)

@export_group("Buff (data-only abilities)")
## Same keys as Unit.apply_buff: damage, damage_pct, speed_pct, attack_speed_pct, armor,
## physical_defence, magical_defence, damage_taken_pct (negative = less damage taken).
@export var buff_mods: Dictionary = {}
## Duration for UNIT abilities (zone buffs last only while you stand in the zone).
@export var buff_duration: float = 8.0

# runtime state (the controller works on a duplicate, so the .tres is never modified)
var cooldown_left: float = 0.0
var uses_left: int = -1

func setup_runtime() -> void:
	cooldown_left = 0.0
	uses_left = max_uses

func is_ready() -> bool:
	return cooldown_left <= 0.0 and uses_left != 0

func consume_use() -> void:
	cooldown_left = cooldown
	if uses_left > 0:
		uses_left -= 1

func buff_id() -> StringName:
	return StringName("dir_" + ability_name)

func target_group() -> String:
	return "Team1" if affects == Affects.ALLIES else "Team2"

func can_target_unit(unit: Unit) -> bool:
	return unit.is_player_unit() == (affects == Affects.ALLIES)

# ─────────────────────────────────────────────────────────────────────────────
#  OVERRIDE THESE for unique abilities
# ─────────────────────────────────────────────────────────────────────────────
## UNIT kind: the chosen unit.
func on_cast_unit(unit: Unit) -> void:
	if not buff_mods.is_empty():
		unit.apply_buff(buff_id(), buff_mods, buff_duration)

## ZONE kind: zone was just placed.
func on_zone_created(_zone: DirectorZone) -> void:
	pass

## A unit walked into the zone (once).
func on_unit_enter(_unit: Unit, _zone: DirectorZone) -> void:
	pass

## A unit left the zone, or the zone ended while it was inside (once).
func on_unit_exit(_unit: Unit, _zone: DirectorZone) -> void:
	pass

## Every tick_interval with ALL units currently inside. Default: refresh buff_mods on them
## (it runs out ~1 second after they leave).
func on_zone_tick(_zone: DirectorZone, units: Array, tick: float) -> void:
	if buff_mods.is_empty():
		return
	for u in units:
		u.apply_buff(buff_id(), buff_mods, tick * 2.5)

func on_zone_expired(_zone: DirectorZone) -> void:
	pass
