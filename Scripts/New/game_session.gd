class_name GameSession
extends RefCounted
## Data that has to SURVIVE a scene change (menu -> stage). Everything is static, so you do NOT
## need an Autoload: just call GameSession.something() from any script.
##
##   MENU scene :  GameSession.add_to_squad(entry) / remove_from_squad(entry) / clear_squad()
##                 GameSession.start_stage(get_tree())
##   STAGE scene:  StageController reads GameSession.squad and spawns it.

## Chosen units, in order. Array of UnitCatalogEntry.
static var squad: Array = []
## Chosen director abilities for the run. Array of DirectorAbility (see DirectorController).
static var director_loadout: Array = []

static var max_squad_size: int = 5
static var allow_duplicates: bool = false

## Set these once (e.g. in your menu's _ready) or pass the path to start_stage().
static var stage_scene_path: String = ""
static var menu_scene_path: String = ""

# ─── squad editing (call these from your UI buttons) ──────────────────────────
static func is_squad_full() -> bool:
	return squad.size() >= max_squad_size

static func squad_has(entry: UnitCatalogEntry) -> bool:
	return squad.has(entry)

## Returns false if the squad is full, the entry is null/has no scene, or it is a not-allowed duplicate.
static func add_to_squad(entry: UnitCatalogEntry) -> bool:
	if entry == null or entry.scene == null:
		return false
	if is_squad_full():
		return false
	if not allow_duplicates and squad.has(entry):
		return false
	squad.append(entry)
	return true

static func remove_from_squad(entry: UnitCatalogEntry) -> void:
	squad.erase(entry)

static func remove_squad_slot(index: int) -> void:
	if index >= 0 and index < squad.size():
		squad.remove_at(index)

static func clear_squad() -> void:
	squad.clear()

static func set_director_loadout(abilities: Array) -> void:
	director_loadout = abilities.duplicate()

# ─── scene flow ───────────────────────────────────────────────────────────────
## Confirm button: load the stage scene. Returns false if nothing was chosen / no path is known.
static func start_stage(tree: SceneTree, path: String = "") -> bool:
	if squad.is_empty():
		return false
	var target := path if path != "" else stage_scene_path
	if target == "":
		push_error("GameSession.start_stage: no stage path (set GameSession.stage_scene_path or pass one)")
		return false
	tree.change_scene_to_file(target)
	return true

static func return_to_menu(tree: SceneTree) -> void:
	if menu_scene_path != "":
		tree.change_scene_to_file(menu_scene_path)
