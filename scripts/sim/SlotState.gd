extends RefCounted
class_name SlotState

var building: BuildingState
var project: ConstructionJob


func is_empty() -> bool:
	return building == null and project == null


func to_dict() -> Dictionary:
	return {
		"building": building.to_dict() if building != null else null,
		"project": project.to_dict() if project != null else null,
	}


static func from_dict(data: Dictionary) -> SlotState:
	var slot := SlotState.new()
	var building_data = data.get("building", null)
	if building_data is Dictionary:
		slot.building = BuildingState.from_dict(building_data)
	var project_data = data.get("project", null)
	if project_data is Dictionary:
		slot.project = ConstructionJob.from_dict(project_data)
	return slot
