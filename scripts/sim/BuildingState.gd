extends RefCounted
class_name BuildingState

var definition_id: StringName
var assigned_workers := 0
var active_recipe_id: StringName = &""
var production_time_left := 0.0
var worker_progress: Array[float] = []
var training_time_left := 0.0
var training_militia := 0


func definition(catalog: GameCatalog) -> BuildingDefinition:
	return catalog.building_definition(definition_id)


func required_workers(catalog: GameCatalog) -> int:
	var building_def := definition(catalog)
	if building_def == null:
		return 1
	var required := building_def.workers_required
	var recipe := active_recipe(catalog)
	if recipe != null:
		required = maxi(required, recipe.workers_required)
	elif not building_def.recipes.is_empty():
		required = maxi(required, building_def.recipes[0].workers_required)
	return required


func can_operate(catalog: GameCatalog) -> bool:
	return assigned_workers >= required_workers(catalog)


func work_speed(catalog: GameCatalog) -> float:
	var required := required_workers(catalog)
	if required <= 0:
		return 1.0 if assigned_workers > 0 else 0.0
	if assigned_workers < required:
		return 0.0
	return float(assigned_workers) / float(required)


func active_recipe(catalog: GameCatalog) -> ProductionRecipe:
	var building_def := definition(catalog)
	if building_def == null or active_recipe_id == &"":
		return null
	for recipe in building_def.recipes:
		if recipe.id == active_recipe_id:
			return recipe
	return null


func work_status(catalog: GameCatalog) -> String:
	var building_def := definition(catalog)
	var display_name := catalog.building_name(definition_id)
	var max_workers := building_def.max_workers if building_def != null else assigned_workers
	var staffing := "%d/%d workers" % [assigned_workers, max_workers]
	if building_def != null and building_def.kind == BuildingDefinition.Kind.MINE:
		if not can_operate(catalog):
			return "%s • %s • idle (needs %d)" % [display_name, staffing, required_workers(catalog)]
		return "%s • %s • mining" % [display_name, staffing]
	if building_def != null and building_def.kind == BuildingDefinition.Kind.BARRACKS:
		if training_time_left > 0.0:
			if not can_operate(catalog):
				return "%s • %s • training paused (needs %d)" % [display_name, staffing, required_workers(catalog)]
			return "%s • %s • training %.1fs" % [display_name, staffing, training_time_left]
		if not can_operate(catalog):
			return "%s • %s • idle (needs %d)" % [display_name, staffing, required_workers(catalog)]
		return "%s • %s • ready to train" % [display_name, staffing]
	if not can_operate(catalog):
		return "%s • %s • idle (needs %d)" % [display_name, staffing, required_workers(catalog)]
	if active_recipe_id != &"":
		return "%s • %s • working %.1fs" % [display_name, staffing, production_time_left]
	if building_def == null or building_def.recipes.is_empty():
		return "%s • %s" % [display_name, staffing]
	return "%s • %s • waiting for inputs" % [display_name, staffing]


func to_dict() -> Dictionary:
	return {
		"definition_id": String(definition_id),
		"assigned_workers": assigned_workers,
		"active_recipe_id": String(active_recipe_id),
		"production_time_left": production_time_left,
		"worker_progress": worker_progress.duplicate(),
		"training_time_left": training_time_left,
		"training_militia": training_militia,
	}


static func from_dict(data: Dictionary) -> BuildingState:
	var building := BuildingState.new()
	building.definition_id = StringName(str(data.get("definition_id", "")))
	building.assigned_workers = int(data.get("assigned_workers", 0))
	building.active_recipe_id = StringName(str(data.get("active_recipe_id", "")))
	building.production_time_left = float(data.get("production_time_left", 0.0))
	building.worker_progress.clear()
	for value in data.get("worker_progress", []):
		building.worker_progress.append(float(value))
	building.training_time_left = float(data.get("training_time_left", 0.0))
	building.training_militia = int(data.get("training_militia", 0))
	return building
