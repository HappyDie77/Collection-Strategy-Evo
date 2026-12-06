
extends Node

enum DamageKind {
	PHYSICAL,
	MAGICAL,
	TRUE_DAMAGE
}

const POPUP_SCENE: PackedScene = preload(
	"res://Scenes/UI/combat_text_popup.tscn"
)

const PHYSICAL_COLOR := Color("#C5C8CE")
const MAGICAL_COLOR := Color("#C58AFF")
const TRUE_COLOR := Color.WHITE
const HEAL_COLOR := Color("#55E68A")
const SHIELD_COLOR := Color("#55BFFF")

const POPUP_HEIGHT := 1.8


func show_damage(
	target: Node3D,
	amount: float,
	kind: DamageKind
) -> void:
	if amount <= 0.0:
		return

	var color: Color
	var black_outline := false

	match kind:
		DamageKind.PHYSICAL:
			color = PHYSICAL_COLOR

		DamageKind.MAGICAL:
			color = MAGICAL_COLOR

		DamageKind.TRUE_DAMAGE:
			color = TRUE_COLOR
			black_outline = true

	_spawn(
		target,
		"-%s" % _format_amount(amount),
		color,
		black_outline
	)


func show_heal(target: Node3D, amount: float) -> void:
	if amount <= 0.0:
		return

	_spawn(
		target,
		"+%s" % _format_amount(amount),
		HEAL_COLOR
	)


func show_shield(target: Node3D, amount: float) -> void:
	if amount <= 0.0:
		return

	_spawn(
		target,
		"+%s" % _format_amount(amount),
		SHIELD_COLOR
	)


func _spawn(
	target: Node3D,
	display_text: String,
	color: Color,
	black_outline: bool = false
) -> void:
	if target == null or not is_instance_valid(target):
		return

	var scene_root := get_tree().current_scene

	if scene_root == null:
		return

	var popup := POPUP_SCENE.instantiate() as CombatTextPopup

	if popup == null:
		push_error("CombatText: Could not instantiate popup scene.")
		return

	scene_root.add_child(popup)

	# Small random offsets prevent repeated numbers from occupying
	# exactly the same position.
	popup.global_position = target.global_position + Vector3(
		randf_range(-0.3, 0.3),
		POPUP_HEIGHT + randf_range(-0.1, 0.2),
		randf_range(-0.2, 0.2)
	)

	popup.play(display_text, color, black_outline)


func _format_amount(amount: float) -> String:
	var value := absf(amount)

	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))

	return "%.1f" % value
