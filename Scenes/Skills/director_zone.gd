class_name DirectorZone
extends Node3D
## A placed zone. Created by DirectorController. It does not use Area3D on purpose: it just
## measures flat (XZ) distance to the units of the affected team every tick, so it works
## no matter how your collision layers are set up.

var ability: DirectorAbility
var radius: float = 4.0
var life_left: float = 10.0
var tick_interval: float = 0.5

var _tick_left: float = 0.0
var _inside: Array = []
var _group: String = "Team1"

func setup(a: DirectorAbility) -> void:
	ability = a
	radius = a.radius
	life_left = a.zone_duration
	tick_interval = maxf(a.tick_interval, 0.1)
	_group = a.target_group()

func _ready() -> void:
	add_child(make_disc(radius, ability.zone_color))
	ability.on_zone_created(self)
	_poll()
	_tick_left = tick_interval

func _physics_process(delta: float) -> void:
	life_left -= delta
	if life_left <= 0.0:
		_expire()
		return
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left = tick_interval
		_poll()

func _poll() -> void:
	var now: Array = []
	var cx := global_position.x
	var cz := global_position.z
	for n in get_tree().get_nodes_in_group(_group):
		if n is Unit and n.health > 0:
			var dx: float = n.global_position.x - cx
			var dz: float = n.global_position.z - cz
			if dx * dx + dz * dz <= radius * radius:
				now.append(n)

	for u in now:
		if not _inside.has(u):
			ability.on_unit_enter(u, self)
	for u in _inside:
		if is_instance_valid(u) and not now.has(u):
			ability.on_unit_exit(u, self)

	_inside = now
	ability.on_zone_tick(self, now, tick_interval)

func _expire() -> void:
	for u in _inside:
		if is_instance_valid(u):
			ability.on_unit_exit(u, self)
	_inside.clear()
	ability.on_zone_expired(self)
	queue_free()

## Flat translucent disc. Also used by the controller for the placement preview.
static func make_disc(r: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = 0.08
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position.y = 0.06
	return mi
