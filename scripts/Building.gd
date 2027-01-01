extends Node3D
class_name Building

@export var display_name: String = "Building"
@export var recipes: Array[ProductionRecipe] = []
@export var tier: int = 1
@export_range(1, 20) var workers_required: int = 1
@export_range(1, 40) var max_workers: int = 4

var settlement: Settlement
var active_recipe: ProductionRecipe
var production_time_left := 0.0
var assigned_workers := 0


func _process(delta: float) -> void:
	if settlement == null:
		return
	if not can_operate():
		return
	if active_recipe == null:
		_start_next_job()
		return
	production_time_left = maxf(0.0, production_time_left - delta * work_speed())
	if production_time_left > 0.0:
		return
	for item_id in active_recipe.outputs:
		settlement.add_item(StringName(item_id), int(active_recipe.outputs[item_id]))
	active_recipe = null


func required_workers() -> int:
	var required := workers_required
	if active_recipe != null:
		required = maxi(required, active_recipe.workers_required)
	elif not recipes.is_empty():
		required = maxi(required, recipes[0].workers_required)
	return required


func can_operate() -> bool:
	return assigned_workers >= required_workers()


func work_speed() -> float:
	var required := required_workers()
	if required <= 0:
		return 1.0 if assigned_workers > 0 else 0.0
	if assigned_workers < required:
		return 0.0
	return float(assigned_workers) / float(required)


func abort_work() -> void:
	if active_recipe != null and settlement != null:
		for item_id in active_recipe.inputs:
			settlement.add_item(StringName(item_id), int(active_recipe.inputs[item_id]))
	active_recipe = null
	production_time_left = 0.0


func work_status() -> String:
	var staffing := "%d/%d workers" % [assigned_workers, max_workers]
	if not can_operate():
		return "%s • %s • idle (needs %d)" % [display_name, staffing, required_workers()]
	if active_recipe != null:
		return "%s • %s • working %.1fs" % [display_name, staffing, production_time_left]
	if recipes.is_empty():
		return "%s • %s" % [display_name, staffing]
	return "%s • %s • waiting for inputs" % [display_name, staffing]


func _start_next_job() -> void:
	if settlement == null or not can_operate():
		return
	for recipe in recipes:
		if assigned_workers < maxi(workers_required, recipe.workers_required):
			continue
		if settlement.consume_items(recipe.inputs):
			active_recipe = recipe
			production_time_left = recipe.duration_seconds
			return
