extends Building
class_name IronMine

const SECONDS_PER_ORE := 4.0

var worker_progress: Array[float] = []


func _process(delta: float) -> void:
	if settlement == null:
		return
	while worker_progress.size() < settlement.miners:
		worker_progress.append(0.0)
	while worker_progress.size() > settlement.miners:
		worker_progress.pop_back()
	var ore_produced := 0
	for worker_index in range(worker_progress.size()):
		worker_progress[worker_index] += delta
		while worker_progress[worker_index] >= SECONDS_PER_ORE:
			worker_progress[worker_index] -= SECONDS_PER_ORE
			ore_produced += 1
	if ore_produced > 0:
		settlement.add_item(&"iron_ore", ore_produced)
