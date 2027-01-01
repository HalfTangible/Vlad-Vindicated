extends Node3D
class_name Building

@export var display_name: String = "Building"
@export var recipes: Array[ProductionRecipe] = []
@export var tier: int = 1

var settlement: Settlement
var active_recipe: ProductionRecipe
var production_time_left := 0.0


func _process(delta: float) -> void:
	if active_recipe == null:
		_start_next_job()
		return
	production_time_left = maxf(0.0, production_time_left - delta)
	if production_time_left > 0.0:
		return
	for item_id in active_recipe.outputs:
		settlement.add_item(StringName(item_id), int(active_recipe.outputs[item_id]))
	active_recipe = null


func _start_next_job() -> void:
	if settlement == null:
		return
	for recipe in recipes:
		if settlement.consume_items(recipe.inputs):
			active_recipe = recipe
			production_time_left = recipe.duration_seconds
			return
