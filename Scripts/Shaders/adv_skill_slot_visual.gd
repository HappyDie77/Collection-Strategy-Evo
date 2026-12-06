extends TextureButton

@onready var but_press: Sprite2D = $but_press
@onready var but_hov: Sprite2D = $but_hov
@onready var cooldown_label: Label = $cooldown_label
@onready var hotkey_label: Label = $key_panel/hotkey_label
@onready var key_panel: Panel = $key_panel


func _on_mouse_entered() -> void:
	but_hov.visible = true

func _on_mouse_exited() -> void:
	but_hov.visible = false

func _on_button_down() -> void:
	but_hov.visible = false
	but_press.visible = true

func _on_button_up() -> void:
	but_hov.visible = true
	but_press.visible = false


## TEMPLATE for the VISUALS of one skill button. Copy it, rename the node paths to yours.
## Expected scene (all optional - delete the lines for things you do not have):
##
##   SkillButton (TextureButton)      <- this script
##   ├─ Link         (Node, script = skill_slot_link.gd, Slot Type / Slot Index set in the Inspector)
##   ├─ Icon         (TextureRect)    the skill picture
##   ├─ Cooldown     (TextureProgressBar, fill mode "Clockwise" or "Top to Bottom", Max Value 100)
##   ├─ CooldownText (Label)          "4.2"
##   └─ KeyLabel     (Label)          "1", "Q" ...
##
## The Link node does ALL the logic (cast on click, hide when empty, grey out). This script only
## decides what things LOOK like.

@onready var link: SkillSlotLink = $Link
@onready var icon: TextureRect = $icon
#@onready var cooldown_bar: TextureProgressBar = get_node_or_null("Cooldown")

func _ready() -> void:
	link.skill_changed.connect(_on_skill_changed)
	link.refreshed.connect(_on_refreshed)

# A different skill is in this slot (new unit selected, or the unit changed form). skill can be null.
func _on_skill_changed(skill: Skill) -> void:
	if skill == null:
		return                                    # the link already hides the button
	tooltip_text = "%s\n%s" % [skill.skill_name, skill.description]
	if icon:
		icon.texture = skill.icon
	if hotkey_label:
		hotkey_label.text = link.get_key_text()
	if not hotkey_label.text:
		key_panel.visible = false

# Runs ~20x per second while the slot has a skill.
func _on_refreshed(_skill: Skill, ratio: float, seconds_left: float, is_ready: bool, usable: bool) -> void:
	#if cooldown_bar:
		#cooldown_bar.value = ratio * 100.0        # 100 = just cast, 0 = ready
	if cooldown_label:
		cooldown_label.text = "" if is_ready else "%.1f" % seconds_left
	var target_modulate := Color.WHITE if usable else Color(1, 1, 1, 0.45)
	modulate = target_modulate
	if cooldown_label:
		# Keep label at full opacity regardless of parent alpha
		cooldown_label.modulate = Color(1, 1, 1, 1.0 / target_modulate.a)
