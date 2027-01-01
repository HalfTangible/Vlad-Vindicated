extends Building
class_name Smelter


func _init() -> void:
	display_name = "Smelter"
	workers_required = 1
	max_workers = 4
	var recipe := ProductionRecipe.new()
	recipe.inputs = {&"iron_ore": 5}
	recipe.outputs = {&"iron_ingot": 1}
	recipe.duration_seconds = 5.0
	recipe.workers_required = 1
	recipes = [recipe]
