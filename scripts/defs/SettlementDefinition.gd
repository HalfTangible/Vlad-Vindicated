extends Resource
class_name SettlementDefinition

@export var id: StringName = &""
@export var display_name: String = ""
@export var settlement_type: StringName = &"village"
@export var starting_population: int = 35
@export var location_features: Array[StringName] = []
@export var position: Vector3 = Vector3.ZERO
@export var visual_scene: PackedScene
@export var faction_id: StringName = &"christians"
@export var province_id: StringName = &"borderlands"
@export var building_slots: int = 2
