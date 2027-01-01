extends Resource
class_name BuildingDefinition

enum Kind { MINE, WORKSHOP, BARRACKS }

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: Kind = Kind.WORKSHOP
@export var visual_scene: PackedScene
@export var construction_workers: int = 2
@export var construction_seconds: float = 8.0
@export var construction_cost: Dictionary = {}
@export var workers_required: int = 1
@export var max_workers: int = 4
@export var recipes: Array[ProductionRecipe] = []
@export var required_features: Array[StringName] = []
@export var mine_seconds_per_unit: float = 4.0
@export var mine_output_id: StringName = &"iron_ore"
@export var training_seconds: float = 6.0
