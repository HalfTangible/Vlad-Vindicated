extends RefCounted
class_name ConstructionJob

var building_id: StringName
var workers: int
var time_left: float


func to_dict() -> Dictionary:
	return {
		"building_id": String(building_id),
		"workers": workers,
		"time_left": time_left,
	}


static func from_dict(data: Dictionary) -> ConstructionJob:
	var job := ConstructionJob.new()
	job.building_id = StringName(str(data.get("building_id", "")))
	job.workers = int(data.get("workers", 0))
	job.time_left = float(data.get("time_left", 0.0))
	return job
