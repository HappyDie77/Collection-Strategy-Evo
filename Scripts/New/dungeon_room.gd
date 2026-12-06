class_name DungeonRoom
extends Node3D
## One room of the dungeon route. A room has NO size or volume on purpose: it simply owns a
## list of enemies. Any enemy unit (team "Team2") that is a CHILD of this node (at any depth)
## is registered automatically; the room is cleared when all of them are dead.
## Move/rotate the room node however you like - only the Marker3D positions below matter.

signal accessible_changed(room: DungeonRoom, value: bool)
signal doors_opened(room: DungeonRoom)
signal doors_closed(room: DungeonRoom)

@export var room_name: String = "Room"
## false = the squad waits at this room's entry_point. It becomes true by itself when the
## previous room is cleared (if that room has unlock_next_room_on_clear on), or from your own script.
@export var accessible: bool = true:
	set(value):
		if accessible == value:
			return
		accessible = value
		accessible_changed.emit(self, value)
## For scripted objectives (capture point, lever, timer). The room only counts as cleared when
## this is true AND every enemy is dead. Leave it true for a plain "kill everything" room.
@export var objective_complete: bool = true

@export_group("Markers")
## Where the squad gathers while the room is locked (put a Marker3D just in front of the door).
@export var entry_point: Node3D
## Where the squad stands inside the room when no enemy is left but the objective is not done.
## Optional - falls back to entry_point, then to this node's own position.
@export var center_point: Node3D

@export_group("Doors")
## The door(s) between THIS room and the next one. Any Node3D works: a StaticBody3D, a CSG box,
## a mesh with a body... If a door has its own open() / close() method it is called instead of
## the default animation, so you can play your own AnimationPlayer.
@export var exit_doors: Array[Node3D] = []
@export var open_exit_doors_on_clear: bool = true
## When this room is cleared, set the NEXT room's accessible = true (done by the DungeonManager).
@export var unlock_next_room_on_clear: bool = true
## Default door animation: sink into the floor, collision is removed immediately.
@export var door_open_time: float = 1.2
@export var door_sink_distance: float = 8.0

var enemies: Array = []
var is_room_cleared: bool = false
var exit_doors_open: bool = false

var _door_home: Dictionary = {}      # door -> original local position
var _door_layers: Dictionary = {}    # CollisionObject3D -> [layer, mask]
var _door_tween: Tween = null

func _ready() -> void:
	_collect_enemies(self)
	for d in exit_doors:
		if d != null:
			_door_home[d] = d.position
			_remember_collision(d)

func _collect_enemies(node: Node) -> void:
	for child in node.get_children():
		if child is Unit:
			if child.team == "Team2":
				register_enemy(child)
		else:
			_collect_enemies(child)

# ─────────────────────────────────────────────────────────────────────────────
#  ENEMIES
# ─────────────────────────────────────────────────────────────────────────────
func register_enemy(u: Unit) -> void:
	if u in enemies:
		return
	enemies.append(u)
	u.died.connect(_on_enemy_died)

func _on_enemy_died(u: Unit) -> void:
	enemies.erase(u)

## Spawn reinforcements into this room (waves, ambushes). They count towards clearing it.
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

# ─────────────────────────────────────────────────────────────────────────────
#  DOORS
# ─────────────────────────────────────────────────────────────────────────────
func open_exit_doors() -> void:
	if exit_doors_open:
		return
	exit_doors_open = true
	if _door_tween != null:
		_door_tween.kill()
	_door_tween = create_tween().set_parallel(true)
	for d in exit_doors:
		if d == null or not is_instance_valid(d):
			continue
		if d.has_method("open"):
			d.call("open")
			continue
		_set_collision_enabled(d, false)     # units can walk through right away
		var home: Vector3 = _door_home.get(d, d.position)
		_door_tween.tween_property(d, "position:y", home.y - door_sink_distance, door_open_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_door_tween.chain().tween_callback(_hide_opened_doors)
	doors_opened.emit(self)

## Closes them again (ambush rooms, "sealed arena" events...).
func close_exit_doors() -> void:
	if not exit_doors_open:
		return
	exit_doors_open = false
	if _door_tween != null:
		_door_tween.kill()
	_door_tween = create_tween().set_parallel(true)
	for d in exit_doors:
		if d == null or not is_instance_valid(d):
			continue
		if d.has_method("close"):
			d.call("close")
			continue
		d.visible = true
		var home: Vector3 = _door_home.get(d, d.position)
		_door_tween.tween_property(d, "position:y", home.y, door_open_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_door_tween.chain().tween_callback(_enable_closed_doors)
	doors_closed.emit(self)

func _hide_opened_doors() -> void:
	for d in exit_doors:
		if d != null and is_instance_valid(d) and not d.has_method("open"):
			d.visible = false

func _enable_closed_doors() -> void:
	for d in exit_doors:
		if d != null and is_instance_valid(d) and not d.has_method("close"):
			_set_collision_enabled(d, true)

func _remember_collision(node: Node) -> void:
	if node is CollisionObject3D:
		_door_layers[node] = [node.collision_layer, node.collision_mask]
	for c in node.get_children():
		_remember_collision(c)

func _set_collision_enabled(node: Node, enabled: bool) -> void:
	if node is CollisionObject3D:
		var saved: Array = _door_layers.get(node, [1, 1])
		node.collision_layer = saved[0] if enabled else 0
		node.collision_mask = saved[1] if enabled else 0
	elif node is CSGShape3D:
		node.use_collision = enabled
	for c in node.get_children():
		_set_collision_enabled(c, enabled)

# ─────────────────────────────────────────────────────────────────────────────
#  HOOKS (called by the DungeonManager)
# ─────────────────────────────────────────────────────────────────────────────
func on_entered() -> void:
	pass

func mark_cleared() -> void:
	is_room_cleared = true
	if open_exit_doors_on_clear:
		open_exit_doors()
