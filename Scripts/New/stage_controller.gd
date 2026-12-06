class_name StageController
extends Node
## Lives in your STAGE scene (one node, next to the DungeonManager). It
##   1. spawns the squad chosen in the menu at your spawn points,
##   2. tells the DungeonManager to start,
##   3. reports how the stage ended through signals your UI listens to.
##
## Two ways to use it:
##   A) Menu scene -> confirm -> change scene -> stage loads -> spawn_on_ready spawns the squad.
##   B) Preparation screen INSIDE the stage: untick spawn_on_ready, show your select UI, and call
##      spawn_squad() from the confirm button.

signal squad_spawned(units: Array)
signal stage_started
signal stage_completed      # every room cleared
signal stage_failed         # every squad member died (or abandon() was called)

@export var dungeon: DungeonManager
## Marker3D nodes where units appear (unit 1 -> first marker, unit 2 -> second ...).
## More units than markers = the extra ones stand in a ring around a marker.
@export var spawn_points: Array[Node3D] = []
## Where units are added. Empty = the current scene root.
@export var spawn_parent: Node
@export var fallback_origin: Vector3 = Vector3.ZERO

@export_group("Flow")
@export var spawn_on_ready: bool = true
@export var start_run_after_spawn: bool = true
## > 0 = units appear one after another with this delay (nice for a drop-in animation).
@export var spawn_interval: float = 0.0

@export_group("Testing")
## Used when GameSession.squad is empty, so you can press F6 on the stage scene and test it directly.
@export var test_scenes: Array[PackedScene] = []

var units: Array = []
var running: bool = false
var _spawning: bool = false
var _finished: bool = false

func _ready() -> void:
	if dungeon == null:
		dungeon = get_tree().get_first_node_in_group("dungeon_manager") as DungeonManager
	if dungeon != null:
		dungeon.dungeon_completed.connect(_on_dungeon_completed)
		if spawn_on_ready:
			dungeon.start_automatically = false   # we start it once the squad exists
			dungeon.auto_battle = false
	if spawn_on_ready:
		spawn_squad.call_deferred()               # one frame later: rooms and markers are ready

func get_squad_scenes() -> Array:
	var out: Array = []
	for entry in GameSession.squad:
		if entry != null and entry.scene != null:
			out.append(entry.scene)
	if out.is_empty():
		out = test_scenes.duplicate()
	if out.size() > GameSession.max_squad_size:
		out = out.slice(0, GameSession.max_squad_size)
	return out

## Spawns every chosen unit as a friendly (Team1) unit. Safe to call only once per stage.
func spawn_squad() -> void:
	if running or _spawning:
		return
	var scenes := get_squad_scenes()
	if scenes.is_empty():
		push_warning("StageController: no squad to spawn (GameSession.squad is empty and no test_scenes set)")
		return
	_spawning = true
	var parent: Node = spawn_parent if spawn_parent != null else get_tree().current_scene
	for i in range(scenes.size()):
		var u := (scenes[i] as PackedScene).instantiate() as Unit
		if u == null:
			push_warning("StageController: squad scene %d is not a Unit scene - skipped" % i)
			continue
		u.team = "Team1"                         # set BEFORE add_child so _ready sees it
		_configure_unit(u, i)
		parent.add_child(u)
		u.global_position = _spawn_position(i)
		u.died.connect(_on_unit_died)
		units.append(u)
		if spawn_interval > 0.0 and i < scenes.size() - 1:
			await get_tree().create_timer(spawn_interval).timeout
	_spawning = false
	running = true
	squad_spawned.emit(units)
	if start_run_after_spawn and dungeon != null:
		dungeon.start_run()
	stage_started.emit()

## Hook for later: apply upgrades / equipped cards from your save data to the unit BEFORE it
## enters the scene (u.data is the unit's UnitData; index = position in the squad).
func _configure_unit(_u: Unit, _index: int) -> void:
	pass

func _spawn_position(i: int) -> Vector3:
	if spawn_points.is_empty():
		var a := TAU * float(i) / float(maxi(GameSession.max_squad_size, 1))
		return fallback_origin + Vector3(cos(a), 0.1, sin(a)) * 2.0
	var n := spawn_points.size()
	var base: Vector3 = spawn_points[i % n].global_position + Vector3(0, 0.1, 0)
	var lap := i / n
	if lap == 0:
		return base
	var a2 := TAU * float(lap) / 6.0
	return base + Vector3(cos(a2), 0, sin(a2)) * 1.2 * float(lap)

func _on_unit_died(u: Unit) -> void:
	units.erase(u)
	if running and not _finished and units.is_empty():
		_finished = true
		running = false
		if dungeon != null:
			dungeon.stop_run()
		stage_failed.emit()

func _on_dungeon_completed() -> void:
	if _finished:
		return
	_finished = true
	running = false
	stage_completed.emit()

## "Retreat" button.
func abandon() -> void:
	if _finished:
		return
	_finished = true
	running = false
	if dungeon != null:
		dungeon.stop_run()
	stage_failed.emit()
