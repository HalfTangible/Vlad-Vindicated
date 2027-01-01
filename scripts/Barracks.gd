extends Building
class_name Barracks

const SOLDIER_SCENE: PackedScene = preload("res://scenes/units/Soldier.tscn")
const SOLDIER_TRAINING_SECONDS := 6.0

var training_time_left := 0.0
var training_militia: Militia


func _process(delta: float) -> void:
	super._process(delta)
	if training_time_left <= 0.0:
		return
	training_time_left = maxf(0.0, training_time_left - delta)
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
	if not settlement.consume_items({&"iron_kit": 1}):
		return false
	settlement.militia -= 1
	training_militia = settlement.militia_units.pop_back()
	training_time_left = SOLDIER_TRAINING_SECONDS
	settlement.state_changed.emit()
	return true
