class_name UnitCatalogEntry
extends Resource
## One selectable unit in your squad-select screen. Make one .tres per unit
## (FileSystem > New Resource > UnitCatalogEntry). The UI reads the display fields,
## the stage reads `scene`.

@export var id: StringName = &""
@export var display_name: String = "Unit"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var rarity: String = "Common"
## The unit scene that gets spawned (the same scene you place in a level today).
@export var scene: PackedScene
