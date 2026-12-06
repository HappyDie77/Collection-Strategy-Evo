# Camera.gd
extends Node3D

@onready var spring_arm_3d: SpringArm3D = $SpringArm3D
@onready var main_camera: Camera3D = $"SpringArm3D/Main Camera"

@export var stats_panel: NodePath
var stats_panel_node: Node = null

@export var zoom_speed: float = 1.0
@export var min_zoom: float = 2.5
@export var max_zoom: float = 20.0
@export var zoom_smoothness: float = 6.0
@export var move_speed: float = 5.0
@export var sprint_multiplier: float = 2.0

# ── Temp test spawning (remove when real spawn system is ready) ────────────────
@export var friendly_unit_scene: PackedScene   # action: spawn_friendly
@export var enemy_unit_scene: PackedScene      # action: spawn_enemy

var target_zoom: float
var last_highlighted: Node = null
var selected_unit_scene: PackedScene = null
var placement_mode: bool = false
var selected_unit: Node = null

# ── Skill keys. Input Map action -> [skill type, index among skills of that type] ──
#   adv_1..adv_4  = keys 1-4  (Advanced skills)       end_1..end_3 = Q, E, R (End skills)
var skill_actions := {
	"1": [Skill.SkillType.ADVANCED, 0],
	"2": [Skill.SkillType.ADVANCED, 1],
	"3": [Skill.SkillType.ADVANCED, 2],
	"4": [Skill.SkillType.ADVANCED, 3],
	"q": [Skill.SkillType.ENDING, 0],
	"e": [Skill.SkillType.ENDING, 1],
	"r": [Skill.SkillType.ENDING, 2],
}
const DIRECTOR_SLOTS := 4          # actions director_1 .. director_4
var _director: Node = null

func _ready() -> void:
	target_zoom = 6

	if stats_panel:
		stats_panel_node = get_node(stats_panel)
	else:
		stats_panel_node = get_tree().root.find_child("StatsPanel", true, false)

	for button in get_tree().get_nodes_in_group("unit_buttons"):
		button.unit_selected.connect(_on_unit_selected)

func _on_unit_selected(scene: PackedScene) -> void:
	selected_unit_scene = scene
	placement_mode = true

func _get_director() -> Node:
	if _director == null or not is_instance_valid(_director):
		_director = get_tree().get_first_node_in_group("director")
	return _director

func _action_pressed(event: InputEvent, action: String) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action, false, true)

# ─────────────────────────────────────────────────────────────────────────────
#  KEYBOARD INPUT
# ─────────────────────────────────────────────────────────────────────────────
func _input(event: InputEvent) -> void:
	# ── Temp spawn hotkeys (renamed from "1"/"2" - those keys are Adv. skills now) ──
	if _action_pressed(event, "spawn_friendly"):
		if friendly_unit_scene:
			selected_unit_scene = friendly_unit_scene
			placement_mode = true
		return
	if _action_pressed(event, "spawn_enemy"):
		if enemy_unit_scene:
			selected_unit_scene = enemy_unit_scene
			placement_mode = true
		return

	# ── Toggle Attack / Defend on the selected unit (action "toggle_mode", key F) ──
	if _action_pressed(event, "toggle_mode"):
		if selected_unit and selected_unit.team == "Team1" and selected_unit.has_method("set_mode"):
			var new_mode = "Defend" if selected_unit.mode == "Attack" else "Attack"
			selected_unit.set_mode(new_mode)
			_refresh_hud()
		return

	# ── Manual skills. While a choice menu is open, 1-4 pick an option, End keys cancel ──
	for action in skill_actions:
		if _action_pressed(event, action):
			_skill_hotkey(skill_actions[action])
			return

	# ── Director abilities ───────────────────────────────────────────────────
	for i in range(DIRECTOR_SLOTS):
		if _action_pressed(event, "director_%d" % (i + 1)):
			var d := _get_director()
			if d:
				d.use_slot(i, selected_unit)
			return

	# ── G: auto-battle (walking the route) on/off. Selected unit, or whole squad if none ──
	if _action_pressed(event, "toggle_auto"):
		_toggle_auto()
		return

	# ── T: auto-cast of Advanced/End skills on/off for ALL friendly units ────────────────
	if _action_pressed(event, "toggle_auto_skills"):
		Unit.auto_cast_all_manual = not Unit.auto_cast_all_manual
		_refresh_hud()
		return

	# ── Esc: cancel unit placement, zone placement and an open choice menu ───────────────
	if event.is_action_pressed("ui_cancel"):
		placement_mode = false
		selected_unit_scene = null
		var d2 := _get_director()
		if d2:
			d2.cancel_placement()
		if selected_unit and selected_unit.has_method("cancel_choice"):
			selected_unit.cancel_choice()

func _skill_hotkey(entry: Array) -> void:
	var u = selected_unit
	if u == null or not is_instance_valid(u) or u.team != "Team1":
		return
	if u.open_choice != null:
		if entry[0] == Skill.SkillType.ADVANCED:
			u.choose_option(entry[1])      # 1-4 = option 1-4
		else:
			u.cancel_choice()              # Q/E/R closes the menu
		return
	u.cast_manual_skill(entry[0], entry[1])

func _toggle_auto() -> void:
	if selected_unit and is_instance_valid(selected_unit):
		if selected_unit.team == "Team1" and selected_unit.has_method("set_auto"):
			selected_unit.set_auto(not selected_unit.auto_enabled)
			_refresh_hud()
	else:
		var dm = get_tree().get_first_node_in_group("dungeon_manager")
		if dm:
			dm.auto_battle = not dm.auto_battle

func _refresh_hud() -> void:
	if stats_panel_node and stats_panel_node.has_method("set_unit"):
		stats_panel_node.set_unit(selected_unit)

# ─────────────────────────────────────────────────────────────────────────────
#  PHYSICS / CAMERA MOVEMENT (unchanged)
# ─────────────────────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	spring_arm_3d.spring_length = lerp(spring_arm_3d.spring_length, target_zoom, delta * zoom_smoothness)

	var move_dir = Vector3.ZERO
	if Input.is_action_pressed("w"): move_dir.z -= 1
	if Input.is_action_pressed("a"): move_dir.x -= 1
	if Input.is_action_pressed("s"): move_dir.z += 1
	if Input.is_action_pressed("d"): move_dir.x += 1

	if move_dir != Vector3.ZERO:
		move_dir = move_dir.normalized()
		var speed = move_speed
		if Input.is_action_pressed("shift"):
			speed *= sprint_multiplier
		var global_move = (transform.basis * move_dir).normalized()
		global_move.y = 0.0
		global_position += global_move * speed * delta

# ─────────────────────────────────────────────────────────────────────────────
#  MOUSE INPUT
# ─────────────────────────────────────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return

	# While a director zone is being placed: left = place, right = cancel
	var director := _get_director()
	if director and director.is_placing():
		if event.button_index == MOUSE_BUTTON_LEFT:
			director.confirm_placement()
			return
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			director.cancel_placement()
			return

	# Right click while a choice menu is open just closes the menu
	if event.button_index == MOUSE_BUTTON_RIGHT and selected_unit and is_instance_valid(selected_unit) \
			and selected_unit.has_method("cancel_choice") and selected_unit.open_choice != null:
		selected_unit.cancel_choice()
		return

	var mouse_pos  = get_viewport().get_mouse_position()
	var from       = main_camera.project_ray_origin(mouse_pos)
	var to         = from + main_camera.project_ray_normal(mouse_pos) * 1000.0
	var space_state = get_world_3d().direct_space_state
	var query      = PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas  = true
	query.collide_with_bodies = true
	query.collision_mask      = 3
	var result = space_state.intersect_ray(query)

	# ── Zoom ─────────────────────────────────────────────────────────────────
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		target_zoom = max(min_zoom, target_zoom - zoom_speed)
		return
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		target_zoom = min(max_zoom, target_zoom + zoom_speed)
		return

	# ── Left click: place unit OR select ─────────────────────────────────────
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if placement_mode and result:
			var instance = selected_unit_scene.instantiate()
			get_tree().current_scene.add_child(instance)
			var spawn_pos   = result["position"]
			spawn_pos.y    += 1
			instance.global_position = spawn_pos
			placement_mode       = false
			selected_unit_scene  = null
			return

		if result:
			var collider  = result["collider"]
			var unit_node = _get_unit_from_collider(collider)
			if unit_node:
				_select_unit(unit_node)
			else:
				_deselect_unit()
		else:
			_deselect_unit()

	# ── Right click: move or attack-target ───────────────────────────────────
	elif event.button_index == MOUSE_BUTTON_RIGHT and selected_unit:
		if selected_unit.team == "Team2":
			return

		var collider    = result["collider"] if result else null
		var target_unit = _get_unit_from_collider(collider)

		# Clicked an enemy unit -> force attack on that target
		if target_unit and target_unit.team != selected_unit.team:
			if selected_unit.has_method("set_attack_target"):
				selected_unit.set_attack_target(target_unit)
			return

		# Clicked ground -> move
		if result:
			if selected_unit.has_method("move_to"):
				selected_unit.move_to(result["position"])

# ─────────────────────────────────────────────────────────────────────────────
#  SELECTION HELPERS
# ─────────────────────────────────────────────────────────────────────────────
func _select_unit(unit: Node) -> void:
	# close a choice menu left open on the previously selected unit
	if selected_unit and selected_unit != unit and is_instance_valid(selected_unit) and selected_unit.has_method("cancel_choice"):
		selected_unit.cancel_choice()

	if last_highlighted and last_highlighted.has_method("highlight"):
		last_highlighted.highlight(false)

	if unit.has_method("highlight"):
		unit.highlight(true)

	last_highlighted = unit
	selected_unit    = unit

	if stats_panel_node and stats_panel_node.has_method("set_unit"):
		stats_panel_node.set_unit(unit)

func _deselect_unit() -> void:
	if selected_unit and is_instance_valid(selected_unit):
		if selected_unit.has_method("cancel_choice"):
			selected_unit.cancel_choice()
		if selected_unit.has_method("highlight"):
			selected_unit.highlight(false)

	selected_unit    = null
	last_highlighted = null

	if stats_panel_node and stats_panel_node.has_method("set_unit"):
		stats_panel_node.set_unit(null)

func _get_unit_from_collider(collider: Node) -> Node:
	var node = collider
	while node:
		if node.has_method("move_to") and node.has_method("highlight"):
			return node
		node = node.get_parent()
	return null
