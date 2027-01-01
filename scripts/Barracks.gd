extends Building
class_name Barracks

const SOLDIER_SCENE: PackedScene = preload("res://scenes/units/Soldier.tscn")
const SOLDIER_TRAINING_SECONDS := 6.0

var training_time_left := 0.0
var training_militia: Militia


func _init() -> void:
	display_name = "Barracks"
	workers_required = 1
	max_workers = 4


func _process(delta: float) -> void:
	super._process(delta)
	if training_time_left <= 0.0:
		return
	if not can_operate():
		return
	training_time_left = maxf(0.0, training_time_left - delta * work_speed())
	if training_time_left == 0.0:
		settlement.soldiers += 1
		if training_militia != null:
			settlement.militia_units.erase(training_militia)
			training_militia.queue_free()
		var soldier := SOLDIER_SCENE.instantiate() as Soldier
		soldier.name = "Soldier %02d" % settlement.soldier_units.size()
		settlement.soldier_units.append(soldier)
		settlement.add_child(soldier)
		soldier.position = Vector3(float((settlement.soldier_units.size() - 1) % 4) * 0.7 - 1.0, 0.85, 3.5 + float((settlement.soldier_units.size() - 1) / 4) * 0.8)
		training_militia = null
		settlement.state_changed.emit()


func start_soldier_training() -> bool:
	if settlement == null or training_time_left > 0.0 or settlement.militia < 1:
		return false
	if not can_operate():
		return false
	if not settlement.consume_items({&"iron_kit": 1}):
		return false
	settlement.militia -= 1
	training_militia = settlement.militia_units.pop_back()
	training_time_left = SOLDIER_TRAINING_SECONDS
	settlement.state_changed.emit()
	return true


func abort_work() -> void:
	super.abort_work()
	if training_time_left <= 0.0 or settlement == null:
		training_time_left = 0.0
		training_militia = null
		return
	settlement.add_item(&"iron_kit", 1)
	settlement.militia += 1
	if training_militia != null:
		settlement.militia_units.append(training_militia)
	training_militia = null
	training_time_left = 0.0
	settlement.state_changed.emit()


func work_status() -> String:
	var staffing := "%d/%d workers" % [assigned_workers, max_workers]
	if training_time_left > 0.0:
		if not can_operate():
			return "%s • %s • training paused (needs %d)" % [display_name, staffing, required_workers()]
		return "%s • %s • training %.1fs" % [display_name, staffing, training_time_left]
	if not can_operate():
		return "%s • %s • idle (needs %d)" % [display_name, staffing, required_workers()]
	return "%s • %s • ready to train" % [display_name, staffing]
