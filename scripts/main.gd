extends Node3D

const CHRISTIAN := "Christian"
const TURKISH := "Turkish"
const STARTING_POPULATION := {
	CHRISTIAN: 120,
	TURKISH: 20,
}
const OTTOMAN_POPULATION := {
	TURKISH: 110,
	CHRISTIAN: 15,
}
const WORKERS_PER_KIT := 2
const POPULATION_PER_UNIT := 5
const FORGE_DURATION := 8.0
const TRAINING_DURATION := 10.0

var population: Dictionary = STARTING_POPULATION.duplicate()
var source_iron := 4
var smith_iron := 0
var smith_workers := 0
var equipment_kits := 0
var recruited_units: Array[String] = []
var deployed_units: Dictionary = {}
var unit_roster_rows: Dictionary = {}
var unit_roster_container: VBoxContainer
var additional_unit_queue: Array[String] = []
var minimum_fill_pending := 0
var next_unit_number := 1
var forging := false
var forge_time_left := 0.0
var forging_workers := 0
var training_unit := ""
var training_source := ""
var training_time_left := 0.0
var auto_forge := false

var population_label: Label
var ottoman_population_label: Label
var smith_label: Label
var iron_label: Label
var kits_label: Label
var forge_button: Button
var forge_progress_label: Label
var training_progress_label: Label
var units_label: Label
var status_label: Label
var worker_spinbox: SpinBox
var culture_select: OptionButton
var garrison_target: SpinBox


func _ready() -> void:
	_create_world()
	_create_interface()
	_refresh_interface()


func _process(delta: float) -> void:
	if forging:
		forge_time_left = maxf(0.0, forge_time_left - delta)
		if forge_time_left == 0.0:
			forging = false
			smith_workers = 0
			forging_workers = 0
			equipment_kits += 1
			status_label.text = "The blacksmith finished a kit; its workers returned to the available population."
	if not training_unit.is_empty():
		training_time_left = maxf(0.0, training_time_left - delta)
		if training_time_left == 0.0:
			recruited_units.append(training_unit)
			status_label.text = "%s finished training and joined the roster." % training_unit
			training_unit = ""
			_add_unit_roster_row(recruited_units.back())
	_advance_automations()
	_refresh_interface()


func _advance_automations() -> void:
	_sync_minimum_fill_queue()
	if training_unit.is_empty():
		if minimum_fill_pending > 0 and _start_training(_selected_culture(), "minimum"):
			minimum_fill_pending -= 1
			_sync_minimum_fill_queue()
		elif not additional_unit_queue.is_empty():
			var queued_culture: String = additional_unit_queue[0]
			if _start_training(queued_culture, "additional"):
				additional_unit_queue.pop_front()
				_sync_minimum_fill_queue()
	if auto_forge and not forging:
		_start_forging(false, true)


func _sync_minimum_fill_queue() -> void:
	var training_count := 1 if not training_unit.is_empty() else 0
	minimum_fill_pending = maxi(0, int(garrison_target.value) - recruited_units.size() - training_count)


func _selected_culture() -> String:
	return CHRISTIAN if culture_select.selected == 0 else TURKISH


func _create_world() -> void:
	var environment := WorldEnvironment.new()
	var world_environment := Environment.new()
	world_environment.background_mode = Environment.BG_SKY
	world_environment.sky = Sky.new()
	world_environment.sky.sky_material = ProceduralSkyMaterial.new()
	world_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_environment.ambient_light_color = Color(0.72, 0.77, 0.82)
	world_environment.ambient_light_energy = 0.65
	environment.environment = world_environment
	add_child(environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	sun.light_energy = 1.2
	add_child(sun)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 37.0, 43.0)
	camera.rotation_degrees = Vector3(-39.0, 0.0, 0.0)
	camera.current = true
	camera.fov = 52.0
	add_child(camera)

	_add_box("Map", Vector3(0.0, -0.8, 0.0), Vector3(66.0, 1.0, 54.0), Color(0.36, 0.49, 0.31))
	_add_box("River", Vector3(0.0, -0.22, 0.0), Vector3(8.0, 0.18, 52.0), Color(0.17, 0.48, 0.69))
	_add_box("Bridge", Vector3(0.0, 0.08, 0.0), Vector3(11.0, 0.42, 3.1), Color(0.53, 0.39, 0.25))
	_add_box("Bridge rail north", Vector3(0.0, 0.42, -1.3), Vector3(10.5, 0.42, 0.18), Color(0.35, 0.25, 0.18))
	_add_box("Bridge rail south", Vector3(0.0, 0.42, 1.3), Vector3(10.5, 0.42, 0.18), Color(0.35, 0.25, 0.18))

	_add_settlement("Wallachian Village", Vector3(-18.0, 0.0, 0.0), Color(0.73, 0.57, 0.37), false)
	_add_settlement("Ottoman Town", Vector3(18.0, 0.0, 0.0), Color(0.77, 0.69, 0.48), true)
	_add_label_3d("RIVER CROSSING", Vector3(0.0, 1.5, -3.6), 30.0, Color(0.89, 0.94, 0.92))


func _add_settlement(title: String, center: Vector3, wall_color: Color, is_ottoman: bool) -> void:
	var settlement_color := Color(0.72, 0.48, 0.34) if is_ottoman else Color(0.72, 0.63, 0.44)
	_add_box(title + " square", center + Vector3(0.0, 0.02, 0.0), Vector3(17.0, 0.08, 18.0), Color(0.48, 0.48, 0.36))

	for row in range(3):
		for column in range(4):
			var x_offset := float(column - 2) * 3.5 + (1.0 if row == 1 else 0.0)
			var z_offset := float(row - 1) * 4.6
			if absf(x_offset) < 2.5 and absf(z_offset) < 2.5:
				continue
			var size := Vector3(2.5, 1.8 + float((row + column) % 2) * 0.5, 2.4)
			_add_box(
				title + " house",
				center + Vector3(x_offset, size.y * 0.5 + 0.12, z_offset),
				size,
				settlement_color
			)
			var roof := _add_box(
				title + " roof",
				center + Vector3(x_offset, size.y + 0.2, z_offset),
				Vector3(2.8, 0.35, 2.7),
				wall_color
			)
			roof.rotation_degrees.y = 45.0

	_add_box("Blacksmith workshop", center + Vector3(4.7, 0.95, 4.0), Vector3(3.7, 1.9, 3.1), Color(0.38, 0.34, 0.29))
	_add_box("Workshop roof", center + Vector3(4.7, 2.0, 4.0), Vector3(4.1, 0.4, 3.5), wall_color)
	if is_ottoman:
		_add_box("Ottoman keep", center + Vector3(-5.7, 1.5, -4.8), Vector3(3.0, 3.0, 3.0), Color(0.57, 0.43, 0.32))
		_add_box("Keep tower", center + Vector3(-5.7, 3.5, -4.8), Vector3(1.5, 1.2, 1.5), wall_color)

	var label_text := title + "\n" + ("OTTOMAN NPC CONTROL" if is_ottoman else "VLAD DRACUL  •  WALLACHIA")
	_add_label_3d(label_text, center + Vector3(0.0, 4.1, -8.3), 34.0, Color(0.98, 0.96, 0.86))


func _add_box(box_name: String, box_position: Vector3, box_size: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = box_name
	var mesh := BoxMesh.new()
	mesh.size = box_size
	instance.mesh = mesh
	instance.position = box_position
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.94
	instance.material_override = material
	add_child(instance)
	return instance


func _add_label_3d(text: String, label_position: Vector3, pixel_size: int, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = label_position
	label.font_size = pixel_size
	label.modulate = color
	label.outline_size = 8
	label.outline_modulate = Color(0.12, 0.15, 0.13, 0.95)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	add_child(label)


func _create_interface() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Interface"
	add_child(layer)

	var title_panel := _make_panel(layer)
	title_panel.position = Vector2(22.0, 20.0)
	title_panel.size = Vector2(380.0, 112.0)
	title_panel.custom_minimum_size = Vector2(340.0, 112.0)
	var title_box := VBoxContainer.new()
	title_panel.add_child(title_box)
	_add_text(title_box, "VLAD VINDICATED", 24)
	_add_text(title_box, "WALLACHIA  •  1460s  •  PROTOTYPE", 13)
	_add_text(title_box, "Manage the crossing, forge, and household troops.", 14)

	var panel := _make_panel(layer)
	panel.name = "ManagementPanel"
	panel.anchor_left = 1.0
	panel.anchor_top = 0.025
	panel.anchor_right = 1.0
	panel.anchor_bottom = 0.975
	panel.offset_left = -500.0
	panel.offset_right = -20.0
	panel.custom_minimum_size.x = 480.0
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)

	_add_text(content, "SETTLEMENTS", 19)
	population_label = _add_text(content, "", 14)
	ottoman_population_label = _add_text(content, "", 14)
	_add_separator(content)

	_add_text(content, "WALLACHIAN BLACKSMITH", 18)
	_add_text(content, "Choose Christian villagers for a smithing job. They are reserved while it runs and return when it finishes.", 13)
	smith_label = _add_text(content, "", 14)
	var worker_row := HBoxContainer.new()
	content.add_child(worker_row)
	worker_spinbox = SpinBox.new()
	worker_spinbox.min_value = 1
	worker_spinbox.max_value = 20
	worker_spinbox.value = WORKERS_PER_KIT
	worker_spinbox.custom_minimum_size.x = 88.0
	worker_row.add_child(worker_spinbox)
	iron_label = _add_text(content, "", 14)
	var iron_button := _make_button("Deliver 1 iron to the smith")
	iron_button.pressed.connect(_on_deliver_iron)
	content.add_child(iron_button)
	forge_button = _make_button("Assign workers and forge 1 kit")
	forge_button.pressed.connect(_on_forge_kit)
	forge_button.gui_input.connect(_on_action_button_gui_input)
	content.add_child(forge_button)
	forge_progress_label = _add_text(content, "", 13)
	kits_label = _add_text(content, "", 14)
	_add_separator(content)

	_add_text(content, "RECRUIT A TRACKED UNIT", 18)
	_add_text(content, "Set a minimum garrison; additional units can be queued separately.", 13)
	culture_select = OptionButton.new()
	culture_select.add_item("Christian")
	culture_select.add_item("Turkish")
	content.add_child(culture_select)
	var garrison_row := HBoxContainer.new()
	garrison_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(garrison_row)
	var garrison_label := _add_text(garrison_row, "Minimum Garrison:", 14)
	garrison_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	garrison_label.custom_minimum_size.x = 175.0
	garrison_target = SpinBox.new()
	garrison_target.min_value = 0
	garrison_target.max_value = 20
	garrison_target.value = 0
	garrison_target.custom_minimum_size = Vector2(110.0, 0.0)
	garrison_target.value_changed.connect(_on_garrison_target_changed)
	garrison_row.add_child(garrison_target)
	var queue_additional_button := _make_button("Queue Additional Unit")
	queue_additional_button.pressed.connect(_on_queue_additional_unit)
	content.add_child(queue_additional_button)
	training_progress_label = _add_text(content, "", 13)
	units_label = _add_text(content, "", 14)
	unit_roster_container = VBoxContainer.new()
	unit_roster_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(unit_roster_container)
	_add_separator(content)
	_add_text(content, "LATEST UPDATE", 15)
	status_label = _add_text(content, "The crossing is open. Your village awaits orders.", 13)

	var note := Label.new()
	note.text = "Red capsules represent deployed soldiers • no movement or combat yet"
	note.position = Vector2(22.0, 860.0)
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color(0.97, 0.95, 0.87))
	layer.add_child(note)


func _make_panel(parent: Node) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.12, 0.12, 0.94)
	style.border_color = Color(0.64, 0.55, 0.37, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _add_text(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.93, 0.92, 0.84))
	parent.add_child(label)
	return label


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 34.0
	return button


func _add_separator(parent: Node) -> void:
	var separator := HSeparator.new()
	parent.add_child(separator)


func _on_deliver_iron() -> void:
	if source_iron <= 0:
		status_label.text = "No iron remains in the Wallachian village stores."
		return
	source_iron -= 1
	smith_iron += 1
	status_label.text = "One iron has been delivered to the Wallachian blacksmith."
	_refresh_interface()


func _on_forge_kit() -> void:
	_start_forging(true, false)
	_refresh_interface()


func _on_action_button_gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index != MOUSE_BUTTON_RIGHT or not mouse_event.pressed:
		return
	auto_forge = not auto_forge
	status_label.text = "Automatic kit production %s." % ("enabled" if auto_forge else "disabled")
	_advance_automations()
	_refresh_interface()
	get_viewport().set_input_as_handled()


func _on_garrison_target_changed(_value: float) -> void:
	_advance_automations()
	_refresh_interface()


func _on_queue_additional_unit() -> void:
	additional_unit_queue.append(_selected_culture())
	status_label.text = "Queued an additional %s unit." % additional_unit_queue.back().to_lower()
	_advance_automations()
	_refresh_interface()


func _add_unit_roster_row(unit_name: String) -> void:
	if unit_roster_rows.has(unit_name):
		return
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_roster_container.add_child(row)
	var unit_label := _add_text(row, unit_name, 14)
	unit_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var deploy_button := _make_button("Deploy")
	deploy_button.pressed.connect(_on_deploy_unit.bind(unit_name))
	row.add_child(deploy_button)
	unit_roster_rows[unit_name] = {
		"button": deploy_button,
		"label": unit_label,
	}


func _on_deploy_unit(unit_name: String) -> void:
	if not recruited_units.has(unit_name) or deployed_units.has(unit_name):
		return
	var deployment_index := deployed_units.size()
	var column := deployment_index % 3
	var row := int(deployment_index / 3)
	var soldier := MeshInstance3D.new()
	soldier.name = "Deployed " + unit_name
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.7
	soldier.mesh = capsule
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.82, 0.12, 0.1)
	material.roughness = 0.78
	soldier.material_override = material
	soldier.position = Vector3(-29.5 - float(column) * 1.5, 0.55, -2.0 + float(row) * 1.5)
	add_child(soldier)
	deployed_units[unit_name] = true
	var row_controls: Dictionary = unit_roster_rows[unit_name]
	var button: Button = row_controls["button"]
	button.text = "Deployed"
	button.disabled = true
	status_label.text = "%s deployed outside the Wallachian Village." % unit_name


func _start_forging(manual: bool, automated: bool) -> bool:
	if forging:
		if manual:
			status_label.text = "The blacksmith is already working on a kit."
		return false
	var workers_to_assign := int(worker_spinbox.value)
	var available_christians := int(population[CHRISTIAN]) - smith_workers
	if workers_to_assign < WORKERS_PER_KIT or workers_to_assign > available_christians:
		if manual:
			status_label.text = "A kit needs at least %d available Christian blacksmith workers." % WORKERS_PER_KIT
		return false
	if automated:
		if smith_iron > 0:
			smith_iron -= 1
		elif source_iron > 0:
			source_iron -= 1
		else:
			return false
	elif smith_iron > 0:
		smith_iron -= 1
	else:
		if manual:
			status_label.text = "Deliver 1 iron to the blacksmith before forging a kit."
		return false
	forging = true
	forge_time_left = FORGE_DURATION
	forging_workers = workers_to_assign
	smith_workers = forging_workers
	if manual:
		status_label.text = "The smith started an %d-second kit job; %d villagers are reserved." % [
			int(FORGE_DURATION),
			forging_workers,
		]
	return true


func _start_training(culture: String, source: String) -> bool:
	if not training_unit.is_empty():
		return false
	var available_selected_population := int(population[culture])
	if culture == CHRISTIAN:
		available_selected_population -= smith_workers
	if available_selected_population < POPULATION_PER_UNIT:
		return false
	if equipment_kits < 1:
		return false
	population[culture] = int(population[culture]) - POPULATION_PER_UNIT
	equipment_kits -= 1
	var unit_name := "%s Company %d" % [culture, next_unit_number]
	next_unit_number += 1
	training_unit = unit_name
	training_source = source
	training_time_left = TRAINING_DURATION
	status_label.text = "%s began %d-second training; five %s villagers and one kit are committed." % [
		unit_name,
		int(TRAINING_DURATION),
		culture.to_lower(),
	]
	return true


func _refresh_interface() -> void:
	if population_label == null:
		return
	population_label.text = "Wallachian Village — Vlad Dracul\nChristian: %d   Turkish: %d\nAvailable for recruitment: Christian %d   Turkish %d" % [
		int(population[CHRISTIAN]),
		int(population[TURKISH]),
		maxi(0, int(population[CHRISTIAN]) - smith_workers),
		int(population[TURKISH]),
	]
	ottoman_population_label.text = "Ottoman Town — Ottoman NPC control\nTurkish: %d   Christian: %d" % [
		int(OTTOMAN_POPULATION[TURKISH]),
		int(OTTOMAN_POPULATION[CHRISTIAN]),
	]
	smith_label.text = "Workers reserved for active job: %d (minimum %d)" % [forging_workers, WORKERS_PER_KIT]
	iron_label.text = "Iron stores: %d   At the smith: %d (1 required per kit)" % [source_iron, smith_iron]
	kits_label.text = "Completed equipment kits: %d" % equipment_kits
	if forging:
		forge_progress_label.text = "Forging… %.1f seconds remaining" % forge_time_left
	else:
		forge_progress_label.text = "Each kit takes %.0f seconds." % FORGE_DURATION
	forge_button.text = "Forge 1 kit  [AUTO: %s]" % ("ON" if auto_forge else "OFF")
	if training_unit.is_empty():
		training_progress_label.text = "Training idle. Each unit takes %.0f seconds." % TRAINING_DURATION
	else:
		training_progress_label.text = "%s training %s… %.1f seconds remaining" % [
			"Minimum-fill" if training_source == "minimum" else "Additional",
			training_unit,
			training_time_left,
		]
	units_label.text = "Minimum garrison: %d   Completed: %d   Training: %d   Minimum pending: %d" % [
		int(garrison_target.value),
		recruited_units.size(),
		1 if not training_unit.is_empty() else 0,
		minimum_fill_pending,
	]
	units_label.text += "\nAdditional units queued: %d" % additional_unit_queue.size()
	units_label.text += "\nUnits on record: %d   Deployed: %d" % [
		recruited_units.size(),
		deployed_units.size(),
	]
