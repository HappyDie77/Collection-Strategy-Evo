class_name ChoiceMenuLink
extends Node
## THE BRIDGE between YOUR option-card UI and the choice menu of a ChoiceSkill (Spell Bank,
## Stance select ...). One of these per menu panel.
##
## Setup:
##   1. Make a Control "panel" that holds your option buttons (up to 4) and a cancel button.
##   2. Add this script as a Node anywhere (e.g. child of the panel).
##   3. In the Inspector:  Panel = your panel,  Option Buttons = your buttons IN ORDER (1..4),
##      Cancel Button = your cancel button (optional),  Title Label / Bank Label (optional).
##   4. Done. It shows the panel when a menu opens, hides it when it closes, clicking a button
##      picks that option. Want custom visuals per option (icon, cost badge)? connect option_updated.
## The HUD hands it the selected unit: hud.gd calls bind_unit(unit) on group "choice_menus".

signal menu_opened(skill: ChoiceSkill, options: Array)
signal menu_closed
## Fires once per button slot when a menu opens. option == null means "this slot is unused" (hide it).
signal option_updated(index: int, option: SkillOption, button: BaseButton)

@export var panel: Control
@export var option_buttons: Array[BaseButton] = []
@export var cancel_button: BaseButton
@export var title_label: Label
## Shows e.g. "Arcana: 3" when the skill has a bank.
@export var bank_label: Label
## true = fills Button.text / tooltip for you. Turn off if you draw everything yourself.
@export var fill_button_text: bool = true

var unit: Unit = null

func _ready() -> void:
	add_to_group("choice_menus")
	for i in range(option_buttons.size()):
		var b := option_buttons[i]
		if b != null:
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(_on_option_pressed.bind(i))
	if cancel_button != null:
		cancel_button.focus_mode = Control.FOCUS_NONE
		cancel_button.pressed.connect(_on_cancel_pressed)
	if panel != null:
		panel.visible = false

func bind_unit(u: Node) -> void:
	if unit != null and is_instance_valid(unit):
		if unit.choice_opened.is_connected(_on_opened):
			unit.choice_opened.disconnect(_on_opened)
			unit.choice_closed.disconnect(_on_closed)
	unit = u as Unit
	if unit != null and not unit.is_player_unit():
		unit = null
	if unit != null:
		unit.choice_opened.connect(_on_opened)
		unit.choice_closed.connect(_on_closed)
		if unit.open_choice != null:
			_on_opened(unit.open_choice, unit.open_choice.get_offered())
			return
	_on_closed(null)

func _on_opened(skill: ChoiceSkill, options: Array) -> void:
	if panel != null:
		panel.visible = true
	if title_label != null:
		title_label.text = skill.skill_name
	if bank_label != null:
		bank_label.text = "%s: %d" % [String(skill.bank_id).capitalize(), skill.get_bank()] if skill.bank_id != &"" else ""
	for i in range(option_buttons.size()):
		var b := option_buttons[i]
		if b == null:
			continue
		if i >= options.size():
			b.visible = false
			option_updated.emit(i, null, b)
			continue
		var o: SkillOption = options[i]
		b.visible = true
		b.disabled = not o.enabled
		b.tooltip_text = o.description if o.enabled else o.disabled_reason
		if fill_button_text and b is Button:
			var cost := "" if o.cost <= 0 else " (%d)" % o.cost
			b.text = "[%d] %s%s" % [i + 1, o.label, cost]
		option_updated.emit(i, o, b)
	menu_opened.emit(skill, options)

func _on_closed(_skill: ChoiceSkill) -> void:
	if panel != null:
		panel.visible = false
	menu_closed.emit()

func _on_option_pressed(index: int) -> void:
	if unit != null and is_instance_valid(unit):
		unit.choose_option(index)

func _on_cancel_pressed() -> void:
	if unit != null and is_instance_valid(unit):
		unit.cancel_choice()
