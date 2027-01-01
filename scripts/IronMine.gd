extends Building
class_name IronMine

const SECONDS_PER_ORE := 4.0

var worker_progress: Array[float] = []


func _init() -> void:
	display_name = "Iron Mine"
	workers_required = 1
	max_workers = 8


func _process(delta: float) -> void:
	if settlement == null:
		return
	while worker_progress.size() < assigned_workers:
		worker_progress.append(0.0)
	while worker_progress.size() > assigned_workers:
		worker_progress.pop_back()
	if not can_operate():
		return
	var ore_produced := 0
	for worker_index in range(worker_progress.size()):
		worker_progress[worker_index] += delta
		while worker_progress[worker_index] >= SECONDS_PER_ORE:
			worker_progress[worker_index] -= SECONDS_PER_ORE
			ore_produced += 1
	if ore_produced > 0:
		settlement.add_item(&"iron_ore", ore_produced)


func abort_work() -> void:
	worker_progress.clear()


func work_status() -> String:
	var staffing := "%d/%d workers" % [assigned_workers, max_workers]
	if not can_operate():
		return "%s • %s • idle (needs %d)" % [display_name, staffing, required_workers()]
	return "%s • %s • mining" % [display_name, staffing]
