extends Building
class_name Blacksmithy


func _init() -> void:
	display_name = "Blacksmithy"
	workers_required = 1
	max_workers = 3
	var recipe := ProductionRecipe.new()
	recipe.inputs = {&"iron_ingot": 1}
	recipe.outputs = {&"iron_kit": 1}
	recipe.duration_seconds = 6.0
	recipe.workers_required = 1
	recipes = [recipe]
