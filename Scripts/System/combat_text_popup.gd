
class_name CombatTextPopup
extends Node3D

@export var lifetime: float = 1.2
@export var rise_height: float = 1.2

@onready var label: Label3D = $combat_text


func _ready() -> void:
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.font_size = 26


func play(
	display_text: String,
	text_color: Color,
	black_outline: bool = false
) -> void:
	label.text = display_text
	label.modulate = text_color

	if black_outline:
		label.outline_size = 12
		label.outline_modulate = Color.BLACK
	else:
		label.outline_size = 0

	var fade_color := text_color
	fade_color.a = 0.0

	var end_position := global_position + Vector3.UP * rise_height

	var tween := create_tween().set_parallel(true)

	# Float upwards.
	tween.tween_property(
		self,
		"global_position",
		end_position,
		lifetime
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Fade out.
	tween.tween_property(
		label,
		"modulate",
		fade_color,
		lifetime
	)

	# Small appearance animation.
	scale = Vector3.ONE * 0.75
	tween.tween_property(
		self,
		"scale",
		Vector3.ONE,
		0.12
	)

	tween.chain().tween_callback(queue_free)
