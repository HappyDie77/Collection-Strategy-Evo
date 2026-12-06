
extends Control

@onready var intro: Label = $CanvasLayer/Stats/Intro
@onready var info: Label = $CanvasLayer/Stats/Info
@onready var health: RichTextLabel = $"CanvasLayer/Stats/Main Stats/Health"
@onready var attack: Label = $"CanvasLayer/Stats/Main Stats/Attack"
@onready var armor: Label = $"CanvasLayer/Stats/Main Stats/Armor"
@onready var physical_defence: Label = $"CanvasLayer/Stats/Main Stats/PhysicalDefence"
@onready var magical_defence: Label = $"CanvasLayer/Stats/Main Stats/MagicalDefence"
@onready var attack_speed: Label = $"CanvasLayer/Stats/Main Stats/AttackSpeed"
@onready var attack_range: Label = $"CanvasLayer/Stats/Main Stats/AttackRange"
@onready var speed: Label = $"CanvasLayer/Stats/Main Stats/Speed"
@onready var mode_label: Label = $"CanvasLayer/Stats/mode_label"
@onready var health_bar: ProgressBar = $CanvasLayer/Stats/HealthBar
@onready var shield_bar: ProgressBar = $CanvasLayer/Stats/ShieldBar
@onready var stats: Panel = $CanvasLayer/Stats
@onready var skills: Control = $CanvasLayer/Skills
@onready var choice_menu: Control = $CanvasLayer/ChoiceMenu

var current_unit: Node = null
var update_timer: float = 0.0
var update_interval: float = 0.1

var _bound_unit: Unit = null


func _ready() -> void:
	clear_stats()
	stats.visible = false
	health.bbcode_enabled = true
	choice_menu.visible = false
	skills.visible = false


func _process(delta: float) -> void:
	if current_unit != null and is_instance_valid(current_unit):
		update_timer += delta

		if update_timer >= update_interval:
			update_timer = 0.0
			update_stats()
	else:
		stats.visible = false
		clear_stats()
		current_unit = null
		_unbind_unit()
		skills.visible = false
		choice_menu.visible = false


# Called by Camera when a unit is selected / deselected
func set_unit(unit: Node) -> void:
	var changed := unit != current_unit
	current_unit = unit

	if unit != null and is_instance_valid(unit):
		update_stats()
		stats.visible = true

		if changed:
			_bind_unit(unit)

		skills.visible = unit.is_player_unit()

	else:
		clear_stats()
		stats.visible = false
		_unbind_unit()
		skills.visible = false
		choice_menu.visible = false


# ═════════════════════════════════════════════════════════════════════════════
# STATS
# ═════════════════════════════════════════════════════════════════════════════

func update_stats() -> void:
	if current_unit == null or not is_instance_valid(current_unit):
		stats.visible = false
		clear_stats()
		return

	# Identity
	intro.text = current_unit.name

	var extra := ""
	if current_unit.is_player_unit():
		extra = " | Auto: %s | Auto skills: %s" % [
			"ON" if current_unit.auto_enabled else "OFF",
			"ON" if (current_unit.auto_cast_manual or Unit.auto_cast_all_manual) else "OFF"
		]

	info.text = "%s | %s%s" % [
		current_unit.team,
		current_unit.unit_class,
		extra
	]

	# Mode
	var m: String = current_unit.mode if "mode" in current_unit else "?"
	mode_label.text = "Mode: %s" % m

	if m == "Attack":
		mode_label.add_theme_color_override("font_color", Color.TOMATO)
	else:
		mode_label.add_theme_color_override("font_color", Color.CORNFLOWER_BLUE)

	# Main stats
	var hp = current_unit.health
	var max_hp = current_unit.max_health
	var sh = current_unit.shield if "shield" in current_unit else 0

	health.text = "Health: %d/%d [color=cyan](+%d)[/color]" % [hp, max_hp, sh]
	attack.text = "Attack: %d" % current_unit.get_damage()
	armor.text = "Armor: %d" % current_unit.get_armor()
	physical_defence.text = "Physical Defence: %d" % current_unit.get_physical_defence()
	magical_defence.text = "Magical Defence: %d" % current_unit.get_magical_defence()
	speed.text = "Speed: %.1f" % current_unit.get_speed()
	attack_range.text = "Attack Range: %.1f" % current_unit.attack_range
	attack_speed.text = "Attack Speed: %.2f" % current_unit.get_attack_cooldown()

	# Health bar
	if max_hp > 0:
		var pct = float(hp) / float(max_hp) * 100.0
		health_bar.value = pct

		if pct > 75:
			health.add_theme_color_override("font_color", Color.WEB_GREEN)
		elif pct > 50:
			health.add_theme_color_override("font_color", Color.YELLOW)
		elif pct > 25:
			health.add_theme_color_override("font_color", Color.DARK_ORANGE)
		else:
			health.add_theme_color_override("font_color", Color.DARK_RED)
	else:
		health_bar.value = 0
		health.add_theme_color_override("font_color", Color.DIM_GRAY)

	# Shield bar
	var msh = current_unit.max_shield if "max_shield" in current_unit else 0

	if msh > 0:
		shield_bar.visible = true
		shield_bar.min_value = 0
		shield_bar.max_value = msh
		shield_bar.value = sh
	else:
		shield_bar.visible = false
		shield_bar.value = 0


func clear_stats() -> void:
	intro.text = "No Unit Selected"
	info.text = ""
	health.text = "Health: --"
	attack.text = "Attack: --"
	physical_defence.text = "Physical Defence: --"
	magical_defence.text = "Magical Defence: --"
	attack_speed.text = "Attack Speed: --"
	attack_range.text = "Attack Range: --"
	armor.text = "Armor: --"
	speed.text = "Speed: --"
	mode_label.text = "Mode: --"

	health_bar.value = 0
	shield_bar.value = 0
	shield_bar.visible = false

	health.add_theme_color_override("font_color", Color.WHITE)
	mode_label.add_theme_color_override("font_color", Color.WHITE)


# ═════════════════════════════════════════════════════════════════════════════
# CHOICE MENU
# ═════════════════════════════════════════════════════════════════════════════

func _on_choice_opened(skill: ChoiceSkill, options: Array) -> void:
	choice_menu.open_for_skill(skill, options)

	# Choice menu population goes here.


func _on_choice_closed(_skill: ChoiceSkill) -> void:
	choice_menu.close_menu()


# ═════════════════════════════════════════════════════════════════════════════
# UNIT SIGNAL CONNECTIONS
# ═════════════════════════════════════════════════════════════════════════════

func _bind_unit(unit: Node) -> void:
	_unbind_unit()
	_bound_unit = unit

	# Give every skill slot the selected unit.
	for link in get_tree().get_nodes_in_group("skill_slots"):
		if link is SkillSlotLink:
			link.bind_unit(unit)

	if unit.has_signal("choice_opened"):
		if not unit.choice_opened.is_connected(_on_choice_opened):
			unit.choice_opened.connect(_on_choice_opened)

	if unit.has_signal("choice_closed"):
		if not unit.choice_closed.is_connected(_on_choice_closed):
			unit.choice_closed.connect(_on_choice_closed)


func _unbind_unit() -> void:
	# Clear the unit from every skill slot.
	for link in get_tree().get_nodes_in_group("skill_slots"):
		if link is SkillSlotLink:
			link.bind_unit(null)

	if _bound_unit != null and is_instance_valid(_bound_unit):
		if _bound_unit.has_signal("choice_opened"):
			if _bound_unit.choice_opened.is_connected(_on_choice_opened):
				_bound_unit.choice_opened.disconnect(_on_choice_opened)

		if _bound_unit.has_signal("choice_closed"):
			if _bound_unit.choice_closed.is_connected(_on_choice_closed):
				_bound_unit.choice_closed.disconnect(_on_choice_closed)

	_bound_unit = null
	choice_menu.visible = false
