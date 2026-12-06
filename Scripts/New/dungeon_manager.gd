class_name DungeonManager
extends Node
## Drives the autobattler route. Put DungeonRoom nodes as CHILDREN of this node:
## their order in the scene tree is the order the squad clears them.
##
## Player units (Unit.team == "Team1") register themselves and ask this node every 0.2s:
##   get_goal_enemy(unit)      -> an enemy alive in the current room to hunt, or null
##   get_goal_point_for(unit)  -> where to walk when there is nothing to hunt
## A room is cleared when ALL its enemies are dead AND objective_complete is true. Then:
##   its exit doors open, the next room is unlocked (if configured) and the route moves on.

signal run_started
signal room_entered(room: DungeonRoom, index: int)
signal room_cleared(room: DungeonRoom, index: int)
signal waiting_at_gate(room: DungeonRoom, index: int)
signal dungeon_completed

## true = the squad starts advancing as soon as units exist. false = nothing moves until you
## call start_run() (hook it to a "Start" button).
@export var start_automatically: bool = true
## Global switch. false = nobody auto-advances (pure manual play).
@export var auto_battle: bool = true
## Squad members stand on a ring of this radius around the goal point so they do not stack.
@export var formation_radius: float = 1.6
@export var check_interval: float = 0.25
## Prints what the manager is doing to the Output panel. Turn off when everything works.
@export var debug_log: bool = true

var rooms: Array = []
var current_index: int = 0
var finished: bool = false
var squad: Array = []

var _timer: float = 0.0
var _announced_enter: int = -1
var _announced_wait: int = -1

func _ready() -> void:
	add_to_group("dungeon_manager")
	for c in get_children():
		if c is DungeonRoom:
			rooms.append(c)
	if rooms.is_empty():
		push_warning("DungeonManager has no DungeonRoom children - nothing to advance to.")
	if not start_automatically:
		auto_battle = false
	_log("ready: %d rooms, auto_battle=%s" % [rooms.size(), auto_battle])

func start_run() -> void:
	auto_battle = true
	_log("run started")
	run_started.emit()

func stop_run() -> void:
	auto_battle = false

func _physics_process(delta: float) -> void:
	_timer += delta
	if _timer < check_interval:
		return
	_timer = 0.0
	_update_flow()

func _update_flow() -> void:
	if finished or rooms.is_empty():
		return
	var room: DungeonRoom = rooms[current_index]

	if not room.accessible:
		if _announced_wait != current_index:
			_announced_wait = current_index
			_log("room %d '%s' is LOCKED - squad waits at its entry point" % [current_index, room.room_name])
			waiting_at_gate.emit(room, current_index)
		return

	if _announced_enter != current_index:
		_announced_enter = current_index
		_log("entering room %d '%s' (%d enemies)" % [current_index, room.room_name, room.alive_enemy_count()])
		room.on_entered()
		room_entered.emit(room, current_index)

	if room.is_cleared():
		_log("room %d '%s' CLEARED" % [current_index, room.room_name])
		room.mark_cleared()                      # opens its exit doors
		room_cleared.emit(room, current_index)
		var next_i := current_index + 1
		if room.unlock_next_room_on_clear and next_i < rooms.size():
			rooms[next_i].accessible = true
		current_index = next_i
		if current_index >= rooms.size():
			finished = true
			_log("DUNGEON COMPLETE")
			dungeon_completed.emit()

# ─────────────────────────────────────────────────────────────────────────────
#  QUERIES used by Unit
# ─────────────────────────────────────────────────────────────────────────────
func has_goal() -> bool:
	return auto_battle and not finished and not rooms.is_empty()

func get_current_room() -> DungeonRoom:
	if finished or rooms.is_empty():
		return null
	return rooms[current_index]

func get_goal_enemy(unit: Unit) -> Node:
	var room := get_current_room()
	if room == null or not room.accessible:
		return null
	return room.get_closest_enemy(unit.global_position)

func get_goal_point_for(unit: Unit) -> Vector3:
	var room := get_current_room()
	if room == null:
		return unit.global_position
	var base: Vector3 = room.get_center_position() if room.accessible else room.get_entry_position()
	return base + _slot_offset(unit)

func _slot_offset(unit: Unit) -> Vector3:
	var n := squad.size()
	if n <= 1:
		return Vector3.ZERO
	var i := squad.find(unit)
	if i < 0:
		return Vector3.ZERO
	var a := TAU * float(i) / float(n)
	return Vector3(cos(a), 0.0, sin(a)) * formation_radius

# ─────────────────────────────────────────────────────────────────────────────
#  SQUAD
# ─────────────────────────────────────────────────────────────────────────────
func register_unit(u: Unit) -> void:
	if u in squad:
		return
	squad.append(u)
	u.died.connect(unregister_unit)
	_log("squad: %s joined (%d units)" % [u.name, squad.size()])

func unregister_unit(u: Unit) -> void:
	squad.erase(u)

# ─────────────────────────────────────────────────────────────────────────────
#  Convenience for level scripts
# ─────────────────────────────────────────────────────────────────────────────
func unlock_room(index: int) -> void:
	if index >= 0 and index < rooms.size():
		rooms[index].accessible = true

func set_objective_complete(index: int, value: bool = true) -> void:
	if index >= 0 and index < rooms.size():
		rooms[index].objective_complete = value

func _log(text: String) -> void:
	if debug_log:
		print("[Dungeon] ", text)
