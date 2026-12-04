class_name UnitData
extends Resource

enum DamageType { PHYSICAL, MAGICAL, TRUE }

#Stats
@export var max_health: int = 100
@export var move_speed: float = 5.0
@export var damage: int = 10
@export var armor: int = 20
@export var physical_defence: int = 10
@export var magical_defence: int = 15

#Attack
@export var attack_range: float = 1.8	#1.8
@export var attack_cooldown: float = 1.0
@export var defend_range: float = 3.5
@export var ranged_range: float = 7.0
@export var attack_count: int = 1
@export var damage_type: DamageType = DamageType.PHYSICAL

#Modes: "Attack" or "Defend"
@export var default_mode: String = "Attack"

#Unit class: "Melee" or "Ranged"
@export var unit_class: String = "Melee"

#Passives
@export var passives: Array[PackedScene]

#Skills (drop .gd skill scripts or skill .tscn scenes here, order matters for Adv/End key slots)
@export var skills: Array[Resource] = []

#Shield regen (optional, 0 = no regen)
@export var shield_regen_per_sec: float = 0.0
@export var shield_regen_delay: float = 3.0
