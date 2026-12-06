class_name SkillSlotLink
extends Node
## THE BRIDGE between ONE of your skill buttons and ONE skill slot of the selected unit.
##
## Setup (per button):
##   1. Add this script as a CHILD Node of your TextureButton (Add Child Node > Node > attach this script).
##   2. In the Inspector set  Slot Type  (Advanced or Ending)  and  Slot Index  (0 = first, 1 = second ...).
##        Advanced slot index 0..3 = keys 1..4      Ending slot index 0..2 = keys Q, E, R
##   3. Optional: set Hotkey Action to the Input Map action of that slot (only used for the key label).
##   4. Connect the two signals below in YOUR visual script (see ui_examples/skill_button_example.gd).
##
## What it does for you:
##   - pressing the button casts the skill (same as pressing its key)
##   - hides the button when the selected unit has no skill in this slot (or is an enemy)
##   - greys the button out when the skill cannot be used
##   - follows the unit's FORM: when the unit changes stance, the slot shows the new skill
## The HUD hands it the selected unit: hud.gd calls  bind_unit(unit)  on every node of group "skill_slots".

## Fires when the skill in this slot is a different one (or null = empty slot).
signal skill_changed(skill: Skill)
## Fires ~20x per second while a skill is in the slot. Put your cooldown visuals here.
##   cooldown_ratio : 1.0 = just cast ... 0.0 = ready      seconds_left : cooldown in seconds
##   is_ready       : cooldown finished                    usable : can be cast right now
signal refreshed(skill: Skill, cooldown_ratio: float, seconds_left: float, is_ready: bool, usable: bool)

@export var slot_type: Skill.SkillType = Skill.SkillType.ADVANCED
@export var slot_index: int = 0
@export var hotkey_action: StringName = &""
@export var hide_when_empty: bool = true
@export var disable_when_unusable: bool = true
@export var refresh_interval: float = 0.05

var unit: Unit = null
var skill: Skill = null
var button: BaseButton = null
var _timer: float = 0.0

func _ready() -> void:
	add_to_group("skill_slots")
	button = get_parent() as BaseButton
	if button != null:
		button.pressed.connect(_on_pressed)
		button.focus_mode = Control.FOCUS_NONE   # Space/Enter must never "click" a skill
	_lookup_skill()

## Called by the HUD whenever the selected unit changes (null = nothing selected).
func bind_unit(u: Node) -> void:
	var callback := Callable(self, "_on_form_changed")

	if unit != null and is_instance_valid(unit):
		if unit.has_signal("form_changed"):
			if unit.is_connected("form_changed", callback):
				unit.disconnect("form_changed", callback)

	unit = u as Unit

	if unit != null and not unit.is_player_unit():
		unit = null

	if unit != null and unit.has_signal("form_changed"):
		if not unit.is_connected("form_changed", callback):
			unit.connect("form_changed", callback)

	_lookup_skill()

func _on_form_changed(_old: StringName, _new: StringName) -> void:
	_lookup_skill()

func _lookup_skill() -> void:
	var found: Skill = null

	if unit != null and is_instance_valid(unit):
		var list: Array = unit.get_skills(slot_type)

		if slot_index >= 0 and slot_index < list.size():
			found = list[slot_index]

	if found != skill:
		skill = found
		skill_changed.emit(skill)

	if button != null and hide_when_empty:
		button.visible = skill != null

func _process(delta: float) -> void:
	_timer += delta

	if _timer < refresh_interval:
		return

	_timer = 0.0

	# Check whether the unit's skill has changed (including form changes).
	_lookup_skill()

	if skill == null:
		return

	if not is_instance_valid(skill) or unit == null or not is_instance_valid(unit):
		skill = null
		_lookup_skill()
		return

	var usable: bool = skill.can_cast() or (
		skill is ChoiceSkill and (skill as ChoiceSkill).is_open
	)

	if button != null and disable_when_unusable:
		button.disabled = not usable

	refreshed.emit(
		skill,
		skill.get_cooldown_ratio(),
		skill.cooldown_left,
		skill.is_ready(),
		usable
	)

func _on_pressed() -> void:
	if unit != null and is_instance_valid(unit):
		unit.cast_manual_skill(slot_type, slot_index)

## "1", "Q" ... for a key label. Needs hotkey_action set and that action to exist in the Input Map.
func get_key_text() -> String:
	if hotkey_action == &"" or not InputMap.has_action(hotkey_action):
		return ""
	var evs := InputMap.action_get_events(hotkey_action)
	if evs.is_empty():
		return ""
	return evs[0].as_text().split(" ")[0]
