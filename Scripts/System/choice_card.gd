
extends Button
class_name ChoiceCard

var normal_crack_scale: float = 10.158
var hover_crack_scale: float = 20.0
var normal_crack_width: float = 0.047
var hover_crack_width: float = 0.069
var tween_duration: float = 0.18

# Set these paths to match the actual children in your card scene.
@export var title_path: NodePath = ^"Title"
@export var description_path: NodePath = ^"Description"
@export var cost_path: NodePath = ^"Cost"
@export var icon_path: NodePath = ^"Icon"

@onready var _mat: ShaderMaterial = $border_art.material
@onready var title_label: Label = get_node_or_null(title_path) as Label
@onready var description_label: RichTextLabel = get_node_or_null(description_path) as RichTextLabel
@onready var cost_label: RichTextLabel = get_node_or_null(cost_path) as RichTextLabel
@onready var icon_rect: TextureRect = get_node_or_null(icon_path) as TextureRect

var _tween: Tween
var _skill: ChoiceSkill
var _option: SkillOption
var _option_enabled: bool = true

func _ready() -> void:
	mouse_entered.connect(_on_hover_changed.bind(true))
	mouse_exited.connect(_on_hover_changed.bind(false))
	pressed.connect(_on_pressed)

	# Give each card its own shader material.
	if _mat != null:
		_mat = _mat.duplicate() as ShaderMaterial
		$border_art.material = _mat


# Called by ChoiceMenu after the card is created.
func setup(skill: ChoiceSkill, option: SkillOption) -> void:
	_skill = skill
	_option = option
	_update_display()


func _update_display() -> void:
	if _option == null:
		return

	# Name
	if title_label:
		title_label.text = _option.label
	else:
		text = _option.label

	# Description
	var description := _option.description

	if not _option.enabled and _option.disabled_reason != "":
		description += "\n\n" 
		#+ _option.disabled_reason

	if description_label:
		description_label.text = description

	# Cost
	if cost_label:
		cost_label.text = "Cost: %d" % _option.cost

	# Icon
	if icon_rect:
		icon_rect.texture = _option.icon

	# Disable options that cannot currently be selected.
	# Keep the normal Button theme style.
	# We handle disabling ourselves to preserve the card artwork.
	disabled = false

	_option_enabled = _option.enabled

	# Grey out unavailable cards without hiding them.
	modulate = Color.WHITE if _option_enabled else Color(0.50, 0.50, 0.50, 1.0)

	# Prevent interaction with unavailable cards.
	mouse_filter = Control.MOUSE_FILTER_STOP if _option_enabled else Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE

	# Tooltip
	tooltip_text = description

	if _option.cost > 0:
		tooltip_text += "\nCost: %d" % _option.cost


func _on_pressed() -> void:
	if not _option_enabled:
		return

	if _skill == null or not is_instance_valid(_skill):
		return

	if _option == null:
		return

	_skill.commit_option(_option)


func _on_hover_changed(hovered: bool) -> void:
	if not _option_enabled or _mat == null:
		return

	if _tween and _tween.is_running():
		_tween.kill()

	_tween = create_tween().set_parallel(true)
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var target_scale := hover_crack_scale if hovered else normal_crack_scale
	var target_width := hover_crack_width if hovered else normal_crack_width

	_tween.tween_property(
		_mat,
		"shader_parameter/crack_scale",
		target_scale,
		tween_duration
	)

	_tween.tween_property(
		_mat,
		"shader_parameter/crack_width",
		target_width,
		tween_duration
	)
