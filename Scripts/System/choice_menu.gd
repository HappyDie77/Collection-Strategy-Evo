extends Control

@export var card_scene: PackedScene
@export var cards_container_path: NodePath = ^"Cards"
@export var cancel_button_path: NodePath = ^"CancelButton"

@onready var cards_container: Container = get_node_or_null(cards_container_path) as Container
@onready var cancel_button: BaseButton = get_node_or_null(cancel_button_path) as BaseButton

var active_skill: ChoiceSkill = null


func _ready() -> void:
	visible = false

	if cancel_button:
		cancel_button.pressed.connect(_on_cancel_pressed)


# Receives the skill and its already-determined list of offered options.
func open_for_skill(skill: ChoiceSkill, options: Array) -> void:
	clear_cards()

	active_skill = skill

	if card_scene == null:
		push_error("ChoiceMenu: No Card Scene assigned.")
		return

	if cards_container == null:
		push_error("ChoiceMenu: Cards container not found.")
		return

	# One card for every option that ChoiceSkill offers.
	for option in options:
		if not option is SkillOption:
			continue

		var card := card_scene.instantiate() as ChoiceCard

		if card == null:
			push_error("ChoiceMenu: Card scene root must have the ChoiceCard script.")
			continue

		cards_container.add_child(card)
		card.setup(skill, option)

	visible = true


# Called when ChoiceSkill emits choice_closed.
func close_menu() -> void:
	active_skill = null
	clear_cards()
	visible = false


func clear_cards() -> void:
	if cards_container == null:
		return

	for card in cards_container.get_children():
		cards_container.remove_child(card)
		card.queue_free()


func _on_cancel_pressed() -> void:
	if active_skill != null and is_instance_valid(active_skill):
		active_skill.close_menu()
	else:
		close_menu()
