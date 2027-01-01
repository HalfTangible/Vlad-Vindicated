extends Node3D
class_name Building

var settlement_id: StringName
var slot_index := -1
var definition_id: StringName
var _visual: Node3D


func bind(p_settlement_id: StringName, p_slot_index: int, building_def: BuildingDefinition) -> void:
	settlement_id = p_settlement_id
	slot_index = p_slot_index
	definition_id = building_def.id
	name = "%s_%d" % [String(building_def.id), slot_index]
	if _visual != null:
		_visual.queue_free()
		_visual = null
	if building_def.visual_scene != null:
		_visual = building_def.visual_scene.instantiate() as Node3D
		if _visual != null:
			add_child(_visual)
