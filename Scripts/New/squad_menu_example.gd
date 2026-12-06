extends Control
## TEMPLATE for your squad-select screen. It has no layout - it only shows WHICH functions your
## buttons call. Put it on the root Control of your menu scene.

## Drag your UnitCatalogEntry .tres files in here (the units the player owns).
@export var catalog: Array[UnitCatalogEntry] = []
## The stage scene that should load when the player confirms.
@export_file("*.tscn") var stage_scene: String = ""
@export var max_squad: int = 5

func _ready() -> void:
	GameSession.stage_scene_path = stage_scene
	GameSession.max_squad_size = max_squad
	# build one button per catalog entry here, then call  _on_unit_button_pressed(entry)  from each

## A unit card was clicked: select it, or deselect it if it is already in the squad.
func _on_unit_button_pressed(entry: UnitCatalogEntry) -> void:
	if GameSession.squad_has(entry):
		GameSession.remove_from_squad(entry)
	else:
		if not GameSession.add_to_squad(entry):
			print("squad is full (or the entry has no scene)")
	_refresh_squad_display()

## A squad slot's "x" button.
func _on_squad_slot_removed(index: int) -> void:
	GameSession.remove_squad_slot(index)
	_refresh_squad_display()

## Confirm / Start button.
func _on_confirm_pressed() -> void:
	if GameSession.squad.is_empty():
		print("pick at least one unit")
		return
	# optional: GameSession.set_director_loadout([my_war_banner, my_second_wind])
	GameSession.start_stage(get_tree())          # loads the stage; StageController spawns the squad

func _refresh_squad_display() -> void:
	# Redraw YOUR squad slots from this list (each is a UnitCatalogEntry):
	for i in range(GameSession.squad.size()):
		var entry: UnitCatalogEntry = GameSession.squad[i]
		# entry.display_name, entry.icon, entry.rarity, entry.description
		pass
	# GameSession.is_squad_full() tells you when to grey out the remaining cards.
