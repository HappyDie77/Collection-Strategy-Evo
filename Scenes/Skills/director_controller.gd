class_name DirectorController
extends Node
## The Director. Put ONE of these in your level, fill `loadout` before the run.
## Keys (Input Map actions): director_1 .. director_4 = loadout slot 1..4.
##   UNIT ability : select a unit, press the key.
##   ZONE ability : press the key, a preview follows the mouse, LEFT click places it,
##                  RIGHT click / Esc cancels (the camera script forwards the clicks).

signal ability_used(ability: DirectorAbility)
signal message(text: String)

@export var loadout: Array[DirectorAbility] = []
## Physics layers the mouse ray can hit when placing a zone (same value your camera uses).
@export_flags_3d_physics var ground_mask: int = 3
@export var show_debug_hud: bool = true

var _abilities: Array = []
var _placing: DirectorAbility = null
var _ghost: MeshInstance3D = null
var _label: Label = null
var _hud_timer: float = 0.0

func _ready() -> void:
	add_to_group("director")
	for a in loadout:
		if a == null:
			continue
		var run_copy: DirectorAbility = a.duplicate()   # never edit the .tres at runtime
		run_copy.setup_runtime()
		_abilities.append(run_copy)
	if show_debug_hud:
		_build_hud()

func _process(delta: float) -> void:
	for a in _abilities:
		if a.cooldown_left > 0.0:
			a.cooldown_left = maxf(0.0, a.cooldown_left - delta)

	if _ghost != null:
		var hit := _raycast_ground()
		if not hit.is_empty():
			_ghost.global_position = hit["position"]

	_hud_timer -= delta
	if _hud_timer <= 0.0:
		_hud_timer = 0.15
		_refresh_hud()

# ─────────────────────────────────────────────────────────────────────────────
#  PUBLIC API (called by camera.gd)
# ─────────────────────────────────────────────────────────────────────────────
func use_slot(index: int, selected: Node) -> void:
	if index < 0 or index >= _abilities.size():
		return
	var a: DirectorAbility = _abilities[index]

	if _placing == a:                 # pressing the same key again cancels
		cancel_placement()
		return
	cancel_placement()

	if not a.is_ready():
		message.emit("%s is not ready" % a.ability_name)
		return

	if a.kind == DirectorAbility.Kind.UNIT:
		if selected == null or not is_instance_valid(selected) or not (selected is Unit) or not a.can_target_unit(selected):
			message.emit("%s: select a valid %s unit first" % [a.ability_name, "friendly" if a.affects == DirectorAbility.Affects.ALLIES else "enemy"])
			return
		a.on_cast_unit(selected)
		a.consume_use()
		ability_used.emit(a)
	else:
		_placing = a
		_ghost = DirectorZone.make_disc(a.radius, Color(a.zone_color.r, a.zone_color.g, a.zone_color.b, 0.2))
		add_child(_ghost)

func is_placing() -> bool:
	return _placing != null

func confirm_placement() -> void:
	if _placing == null:
		return
	var hit := _raycast_ground()
	if hit.is_empty():
		return
	var a := _placing
	var zone := DirectorZone.new()
	zone.setup(a)
	get_tree().current_scene.add_child(zone)
	zone.global_position = hit["position"]
	a.consume_use()
	ability_used.emit(a)
	cancel_placement()

func cancel_placement() -> void:
	_placing = null
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null

# ─────────────────────────────────────────────────────────────────────────────
func _raycast_ground() -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return {}
	var mp := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mp)
	var to := from + cam.project_ray_normal(mp) * 1000.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = ground_mask
	q.collide_with_areas = false
	return get_viewport().world_3d.direct_space_state.intersect_ray(q)

# ─────────────────────────────────────────────────────────────────────────────
#  Tiny debug HUD (bottom-left). Replace with your own UI later; read _abilities
#  through get_abilities().
# ─────────────────────────────────────────────────────────────────────────────
func get_abilities() -> Array:
	return _abilities

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_label.offset_left = 16.0
	_label.offset_top = -150.0
	_label.offset_right = 420.0
	_label.offset_bottom = -16.0
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_label)
	message.connect(func(t: String): _flash(t))

var _flash_text: String = ""
var _flash_left: float = 0.0

func _flash(t: String) -> void:
	_flash_text = t
	_flash_left = 2.5

func _refresh_hud() -> void:
	if _label == null:
		return
	if _flash_left > 0.0:
		_flash_left -= 0.15
	var lines: Array = []
	if _flash_left > 0.0:
		lines.append(_flash_text)
	if _placing != null:
		lines.append("Placing %s - left click = place, right click = cancel" % _placing.ability_name)
	for i in range(_abilities.size()):
		var a: DirectorAbility = _abilities[i]
		var status := "READY"
		if a.uses_left == 0:
			status = "no uses left"
		elif a.cooldown_left > 0.0:
			status = "%.1fs" % a.cooldown_left
		lines.append("[%s] %s - %s" % [_key_text("director_%d" % (i + 1)), a.ability_name, status])
	_label.text = "\n".join(lines)

func _key_text(action: String) -> String:
	if not InputMap.has_action(action):
		return "?"
	var evs := InputMap.action_get_events(action)
	if evs.is_empty():
		return "?"
	return evs[0].as_text().split(" ")[0]
