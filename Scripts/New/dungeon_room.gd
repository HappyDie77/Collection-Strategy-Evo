class_name DungeonRoom
extends Node3D
## One room / map point of the dungeon route.
## Put enemy unit scenes (team "Team2") as children (anywhere below this node) and they
## are registered automatically. The DungeonManager asks the room whether it is cleared.

signal accessible_changed(room: DungeonRoom, value: bool)

@export var room_name: String = "Room"
## false = the squad waits at the entry point (the "gate"). Set it to true from your own
## scripts/triggers to open the way (capture point done, lever pulled, timer ...).
@export var accessible: bool = true:
	set(value):
		if accessible == value:
			return
		accessible = value
		_apply_gate()
		accessible_changed.emit(self, value)
## For scripted objectives. The room only counts as cleared when this is true AND all enemies are dead.
@export var objective_complete: bool = true

@export_group("Markers")
## Where the squad gathers while the room is locked (put it just before the door).
@export var entry_point: Node3D
## Where the squad walks inside the room when there is nothing to kill yet (falls back to entry_point).
@export var center_point: Node3D
## Optional door/barrier. Hidden and its collision layer removed while the room is accessible.
@export var gate_node: Node3D

var enemies: Array = []
var is_room_cleared: bool = false
var _gate_layer: int = 0

func _ready() -> void:
	_collect_enemies(self)
	if gate_node is CollisionObject3D:
		_gate_layer = gate_node.collision_layer
	_apply_gate()

func _collect_enemies(node: Node) -> void:
	for child in node.get_children():
		if child is Unit:
			if child.team == "Team2":
				register_enemy(child)
		else:
			_collect_enemies(child)

func _apply_gate() -> void:
	if not is_node_ready() or gate_node == null:
		return
	gate_node.visible = not accessible
	if gate_node is CollisionObject3D:
		gate_node.collision_layer = 0 if accessible else _gate_layer

# ─────────────────────────────────────────────────────────────────────────────
func register_enemy(u: Unit) -> void:
	if u in enemies:
		return
	enemies.append(u)
	u.died.connect(_on_enemy_died)

func _on_enemy_died(u: Unit) -> void:
	enemies.erase(u)

## Spawn reinforcements into this room (wave events, ambushes...).
func spawn_enemy(scene: PackedScene, world_pos: Vector3) -> Unit:
	var u := scene.instantiate() as Unit
	u.team = "Team2"
	add_child(u)
	u.global_position = world_pos
	register_enemy(u)
	is_room_cleared = false
	return u

func _prune() -> void:
	var i := enemies.size() - 1
	while i >= 0:
		if not is_instance_valid(enemies[i]) or enemies[i].health <= 0:
			enemies.remove_at(i)
		i -= 1

func alive_enemy_count() -> int:
	_prune()
	return enemies.size()

func is_cleared() -> bool:
	return alive_enemy_count() == 0 and objective_complete

func get_closest_enemy(from: Vector3) -> Node:
	_prune()
	var best: Node = null
	var best_d := INF
	for e in enemies:
		var d := from.distance_squared_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best

func get_entry_position() -> Vector3:
	return entry_point.global_position if entry_point else global_position

func get_center_position() -> Vector3:
	return center_point.global_position if center_point else get_entry_position()

## Hooks for level scripts (extend this class or connect to the manager's signals).
func on_entered() -> void:
	pass

func mark_cleared() -> void:
	is_room_cleared = true
