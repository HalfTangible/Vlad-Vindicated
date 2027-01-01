extends Node3D

const MAP_SIZE := Vector3(64.0, 0.6, 48.0)
const CARGO_ITEMS: Array[StringName] = [&"iron_ore", &"iron_ingot", &"iron_kit"]
const VILLAGE_SCENE: PackedScene = preload("res://scenes/settlements/Village.tscn")
const TOWN_SCENE: PackedScene = preload("res://scenes/settlements/Town.tscn")
const CITY_SCENE: PackedScene = preload("res://scenes/settlements/City.tscn")
const IRON_MINE_SCENE: PackedScene = preload("res://scenes/buildings/IronMine.tscn")
const BARRACKS_SCENE: PackedScene = preload("res://scenes/buildings/Barracks.tscn")
const SMELTER_SCENE: PackedScene = preload("res://scenes/buildings/Smelter.tscn")
const BLACKSMITHY_SCENE: PackedScene = preload("res://scenes/buildings/Blacksmithy.tscn")
const BUILDING_SCENES: Dictionary = {
	&"iron_mine": IRON_MINE_SCENE,
	&"smelter": SMELTER_SCENE,
	&"blacksmithy": BLACKSMITHY_SCENE,
	&"barracks": BARRACKS_SCENE,
}
const BUILDING_LABELS: Dictionary = {
	&"iron_mine": "Iron Mine",
	&"smelter": "Smelter",
	&"blacksmithy": "Blacksmithy",
	&"barracks": "Barracks",
}
var settlements: Dictionary = {}

var settlement_labels: Dictionary = {}
var caravan_controls: Dictionary = {}
var construction_controls: Dictionary = {}
var in_transit_label: Label
var status_label: Label


func _ready() -> void:
	_create_environment()
	_create_map()
	_create_settlements()
	_create_interface()
	_refresh_interface()


func _process(_delta: float) -> void:
	_refresh_interface()


func _create_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = ProceduralSkyMaterial.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.73, 0.79, 0.82)
	environment.ambient_light_energy = 0.7
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	sun.light_energy = 1.25
	add_child(sun)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 40.0, 48.0)
	camera.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
	camera.fov = 50.0
	camera.current = true
	add_child(camera)


func _create_map() -> void:
	_add_box("Map", Vector3(0.0, -0.45, 0.0), MAP_SIZE, Color(0.36, 0.5, 0.33))
	_add_box("River", Vector3(-12.0, -0.08, 17.0), Vector3(31.0, 0.12, 5.5), Color(0.18, 0.49, 0.68))
	_add_box("Mountain foot", Vector3(-26.0, 1.6, -8.0), Vector3(12.0, 3.2, 14.0), Color(0.39, 0.4, 0.35))

	var peak := MeshInstance3D.new()
	peak.name = "Mountain peak"
	var peak_mesh := CylinderMesh.new()
	peak_mesh.top_radius = 0.0
	peak_mesh.bottom_radius = 7.5
	peak_mesh.height = 12.0
	peak.mesh = peak_mesh
	peak.position = Vector3(-26.0, 7.4, -9.0)
	peak.material_override = _material(Color(0.46, 0.45, 0.4))
	add_child(peak)

	_add_box("Mountain village clearing", Vector3(-15.0, -0.03, -7.0), Vector3(13.0, 0.08, 11.0), Color(0.49, 0.49, 0.36))
	_add_box("River village clearing", Vector3(-14.0, -0.02, 10.0), Vector3(14.0, 0.08, 10.0), Color(0.49, 0.49, 0.36))
	_add_box("Town square", Vector3(16.0, 0.02, -1.0), Vector3(18.0, 0.12, 17.0), Color(0.5, 0.48, 0.38))


func _create_settlements() -> void:
	_make_settlement(
		"Mountain Village",
		"Village",
		35,
		Vector3(-15.0, 0.0, -7.0),
		[&"iron_veins"]
	)
	_make_settlement("River Village", "Village", 35, Vector3(-14.0, 0.0, 10.0))
	_make_settlement("Ironworks Town", "Town", 55, Vector3(16.0, 0.0, -1.0))


func _make_settlement(
	settlement_name: String,
	kind: String,
	starting_population: int,
	settlement_position: Vector3,
	features: Array[StringName] = []
) -> Settlement:
	var packed_scene: PackedScene
	match kind:
		"Town":
			packed_scene = TOWN_SCENE
		"City":
			packed_scene = CITY_SCENE
		_:
			packed_scene = VILLAGE_SCENE
	var settlement := packed_scene.instantiate() as Settlement
	settlement.name = settlement_name.replace(" ", "")
	settlement.display_name = settlement_name
	settlement.settlement_type = kind
	settlement.population = starting_population
	settlement.location_features = features
	settlement.position = settlement_position
	settlement.state_changed.connect(_refresh_interface)
	settlements[settlement_name] = settlement
	add_child(settlement)
	_add_label_3d(
		settlement_name + "\nChristian " + kind,
		settlement_position + Vector3(0.0, 3.5, -5.5),
		30
	)
	return settlement


func _create_interface() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Interface"
	add_child(layer)

	var panel := PanelContainer.new()
	panel.name = "ManagementPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.02
	panel.anchor_bottom = 0.98
	panel.offset_left = -500.0
	panel.offset_right = -18.0
	panel.add_theme_stylebox_override("panel", _panel_style())
	layer.add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 7)
	scroll.add_child(content)

	_add_text(content, "SETTLEMENTS & SUPPLY", 20)
	_add_text(content, "Three Christian settlements • independent inventories", 13)
	_add_separator(content)
	_add_settlement_controls(content, "Mountain Village")
	_add_separator(content)
	_add_settlement_controls(content, "Ironworks Town")
	_add_separator(content)
	_add_settlement_controls(content, "River Village")
	_add_separator(content)
	_add_text(content, "CARAVANS IN TRANSIT", 17)
	in_transit_label = _add_text(content, "No caravans are in transit.", 12)
	_add_separator(content)
	_add_text(content, "PRODUCTION TIMES", 15)
	_add_text(content, "Mine: 1 ore per assigned miner / 4 sec • Smelt: 5 ore → 1 ingot / 5 sec at minimum staff • Forge: 1 ingot → 1 kit / 6 sec at minimum staff", 12)
	_add_text(content, "Extra workers speed recipe buildings and barracks. Caravans take 6 sec and 1 trader • Soldier training: 6 sec at minimum staff", 12)
	status_label = _add_text(content, "Construct buildings, then assign workers to each one.", 13)


func _add_caravan_controls(parent: VBoxContainer, source: Settlement) -> void:
	_add_text(parent, "CARAVANS • " + source.display_name.to_upper(), 14)
	_add_text(parent, "Choose cargo, amount and destination. Deploy needs 1 free resident as a trader; that trader joins the destination on arrival. Empty caravans can be reused here.", 11)
	var available_label := _add_text(parent, "Available: none", 12)
	var form := GridContainer.new()
	form.columns = 2
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(form)
	_add_form_label(form, "Destination")
	var destination_select := OptionButton.new()
	destination_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var destinations: Array[String] = []
	for settlement_name in settlements:
		if settlement_name == source.display_name:
			continue
		destinations.append(settlement_name)
		destination_select.add_item(settlement_name)
	form.add_child(destination_select)
	_add_form_label(form, "Cargo")
	var item_select := OptionButton.new()
	item_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item_id in CARGO_ITEMS:
		item_select.add_item(_item_label(item_id))
	form.add_child(item_select)
	_add_form_label(form, "Amount")
	var quantity := SpinBox.new()
	quantity.min_value = 1
	quantity.max_value = 100
	quantity.value = 5
	quantity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_child(quantity)
	var deploy_button := Button.new()
	deploy_button.text = "Deploy Caravan"
	deploy_button.custom_minimum_size.y = 32.0
	deploy_button.pressed.connect(_deploy_caravan.bind(source))
	parent.add_child(deploy_button)
	var result_label := _add_text(parent, "", 12)
	caravan_controls[source.display_name] = {
		"available": available_label,
		"destination": destination_select,
		"destinations": destinations,
		"item": item_select,
		"quantity": quantity,
		"deploy": deploy_button,
		"result": result_label,
	}


func _deploy_caravan(source: Settlement) -> void:
	var controls: Dictionary = caravan_controls[source.display_name]
	var destination_select: OptionButton = controls["destination"]
	var destinations: Array[String] = controls["destinations"]
	var destination: Settlement = settlements[destinations[destination_select.selected]]
	var item_id := CARGO_ITEMS[(controls["item"] as OptionButton).selected]
	var quantity := int((controls["quantity"] as SpinBox).value)
	var caravan := source.deploy_caravan(destination, item_id, quantity, self, 6.0)
	var result: Label = controls["result"]
	if caravan == null:
		if source.available_population() < Settlement.CARAVAN_TRADERS_REQUIRED:
			result.text = "Need %d available resident to send as a trader." % Settlement.CARAVAN_TRADERS_REQUIRED
			status_label.text = "%s has no free population for a caravan trader." % source.display_name
		else:
			result.text = "Not enough %s to deploy %d." % [_item_label(item_id).to_lower(), quantity]
			status_label.text = "%s lacks the selected cargo batch." % source.display_name
	else:
		result.text = "%s deployed to %s with %d %s and 1 trader." % [
			caravan.name,
			destination.display_name,
			quantity,
			_item_label(item_id).to_lower(),
		]
		status_label.text = result.text
	_refresh_interface()


func _item_label(item_id: StringName) -> String:
	match item_id:
		&"iron_ore":
			return "Iron ore"
		&"iron_ingot":
			return "Iron ingots"
		&"iron_kit":
			return "Iron kits"
		_:
			return String(item_id)


func _add_settlement_controls(parent: VBoxContainer, key: String) -> void:
	var settlement: Settlement = settlements[key]
	_add_text(parent, key.to_upper() + "  •  " + settlement.settlement_type.to_upper(), 16)
	_add_text(parent, "Building slots: %d • Features: %s" % [
		settlement.building_limit,
		"iron veins" if settlement.location_features.has(&"iron_veins") else "none",
	], 12)
	_add_text(parent, "Construction: %d workers • %.0f sec" % [
		settlement.construction_workers_required,
		settlement.construction_duration_seconds,
	], 12)
	var state_label := _add_text(parent, "", 13)
	settlement_labels[key] = state_label
	_add_button(parent, "Raise militia (5 population)", _raise_militia.bind(settlement))
	_add_building_slots(parent, settlement)
	_add_caravan_controls(parent, settlement)


func _add_building_slots(parent: VBoxContainer, settlement: Settlement) -> void:
	var slot_controls: Array[Dictionary] = []
	for slot_index in range(settlement.building_limit):
		var row := VBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(row)
		var slot_label := _add_text(row, "Slot %d: Empty" % (slot_index + 1), 12)
		var controls_row := HBoxContainer.new()
		controls_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(controls_row)
		var options := OptionButton.new()
		options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var building_types: Array[StringName] = []
		for building_type in BUILDING_SCENES:
			if not settlement.can_build(building_type):
				continue
			building_types.append(building_type)
			options.add_item(BUILDING_LABELS[building_type])
		controls_row.add_child(options)
		var construct_button := Button.new()
		construct_button.text = "Construct"
		construct_button.pressed.connect(
			_start_building_construction.bind(settlement, slot_index, options, building_types)
		)
		controls_row.add_child(construct_button)
		var cancel_button := Button.new()
		cancel_button.text = "Cancel construction"
		cancel_button.pressed.connect(_cancel_building_construction.bind(settlement, slot_index))
		row.add_child(cancel_button)
		var worker_row := HBoxContainer.new()
		worker_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(worker_row)
		var assign_button := Button.new()
		assign_button.text = "Assign worker"
		assign_button.pressed.connect(_assign_building_worker.bind(settlement, slot_index))
		worker_row.add_child(assign_button)
		var remove_button := Button.new()
		remove_button.text = "Remove worker"
		remove_button.pressed.connect(_remove_building_worker.bind(settlement, slot_index))
		worker_row.add_child(remove_button)
		var demolish_button := Button.new()
		demolish_button.text = "Demolish"
		demolish_button.pressed.connect(_demolish_building.bind(settlement, slot_index))
		worker_row.add_child(demolish_button)
		var train_button := Button.new()
		train_button.text = "Train 1 soldier (1 militia + 1 kit)"
		train_button.pressed.connect(_train_soldier.bind(settlement, slot_index))
		row.add_child(train_button)
		slot_controls.append({
			"label": slot_label,
			"options": options,
			"types": building_types,
			"button": construct_button,
			"construct_row": controls_row,
			"cancel": cancel_button,
			"worker_row": worker_row,
			"assign": assign_button,
			"remove": remove_button,
			"demolish": demolish_button,
			"train": train_button,
		})
	construction_controls[settlement.display_name] = slot_controls


func _start_building_construction(
	settlement: Settlement,
	slot_index: int,
	options: OptionButton,
	building_types: Array[StringName]
) -> void:
	if building_types.is_empty():
		status_label.text = "%s has no compatible building types." % settlement.display_name
		return
	var building_type := building_types[options.selected]
	if settlement.begin_building_construction(
		slot_index,
		building_type,
		BUILDING_SCENES[building_type]
	):
		status_label.text = "%s began construction of %s." % [
			settlement.display_name,
			BUILDING_LABELS[building_type],
		]
	else:
		status_label.text = "Construction needs an empty slot and %d available workers." % settlement.construction_workers_required


func _cancel_building_construction(settlement: Settlement, slot_index: int) -> void:
	if settlement.cancel_building_construction(slot_index):
		status_label.text = "%s canceled construction in slot %d; builders returned to the free population." % [
			settlement.display_name,
			slot_index + 1,
		]
	else:
		status_label.text = "%s has no construction to cancel in slot %d." % [
			settlement.display_name,
			slot_index + 1,
		]


func _assign_building_worker(settlement: Settlement, slot_index: int) -> void:
	var building := settlement.slot_building(slot_index)
	if building == null:
		status_label.text = "Construct a building in that slot before assigning workers."
	elif settlement.assign_worker_to_slot(slot_index):
		status_label.text = "One resident joined %s at %s." % [building.display_name, settlement.display_name]
	elif building.assigned_workers >= building.max_workers:
		status_label.text = "%s is already at its worker capacity." % building.display_name
	else:
		status_label.text = "%s has no available population to assign." % settlement.display_name


func _remove_building_worker(settlement: Settlement, slot_index: int) -> void:
	var building := settlement.slot_building(slot_index)
	if building == null:
		status_label.text = "There is no building in that slot to remove workers from."
	elif settlement.remove_worker_from_slot(slot_index):
		status_label.text = "One worker left %s and returned to %s's free population." % [
			building.display_name,
			settlement.display_name,
		]
	else:
		status_label.text = "%s has no assigned workers to remove." % building.display_name


func _demolish_building(settlement: Settlement, slot_index: int) -> void:
	var building := settlement.slot_building(slot_index)
	var building_name := building.display_name if building != null else "building"
	if settlement.demolish_building(slot_index):
		status_label.text = "%s demolished %s; workers returned and unfinished work was refunded." % [
			settlement.display_name,
			building_name,
		]
	else:
		status_label.text = "%s has no completed building to demolish in slot %d." % [
			settlement.display_name,
			slot_index + 1,
		]


func _raise_militia(settlement: Settlement) -> void:
	if settlement.raise_militia():
		status_label.text = "%s raised one militia (5 population)." % settlement.display_name
	else:
		status_label.text = "%s needs 5 available population to raise militia." % settlement.display_name


func _train_soldier(settlement: Settlement, slot_index: int) -> void:
	var barracks := settlement.slot_building(slot_index) as Barracks
	if barracks == null:
		status_label.text = "That slot has no Barracks to train soldiers."
	elif barracks.start_soldier_training():
		status_label.text = "Militia began soldier training at %s; one iron kit is committed." % settlement.display_name
	elif not barracks.can_operate():
		status_label.text = "%s needs at least %d assigned workers before training." % [
			barracks.display_name,
			barracks.required_workers(),
		]
	else:
		status_label.text = "Soldier training needs available militia, one iron kit, and an idle staffed barracks."


func _refresh_interface() -> void:
	if status_label == null:
		return
	for key in settlement_labels:
		var settlement: Settlement = settlements[key]
		settlement_labels[key].text = _settlement_summary(settlement)
		var slot_controls: Array = construction_controls[key]
		for slot_index in range(slot_controls.size()):
			var slot_control: Dictionary = slot_controls[slot_index]
			var slot_label: Label = slot_control["label"]
			var options: OptionButton = slot_control["options"]
			var construct_button: Button = slot_control["button"]
			var construct_row: Control = slot_control["construct_row"]
			var cancel_button: Button = slot_control["cancel"]
			var worker_row: Control = slot_control["worker_row"]
			var assign_button: Button = slot_control["assign"]
			var remove_button: Button = slot_control["remove"]
			var demolish_button: Button = slot_control["demolish"]
			var train_button: Button = slot_control["train"]
			var slot: Dictionary = settlement.building_slots[slot_index]
			var building := slot["building"] as Building
			var is_empty: bool = building == null and slot["project"] == null
			var is_constructing: bool = slot["project"] != null
			slot_label.text = "Slot %d: %s" % [
				slot_index + 1,
				settlement.construction_status(slot_index),
			]
			construct_row.visible = is_empty
			cancel_button.visible = is_constructing
			worker_row.visible = building != null
			options.disabled = not is_empty
			construct_button.disabled = (
				not is_empty
				or settlement.available_population() < settlement.construction_workers_required
				or options.item_count == 0
			)
			cancel_button.disabled = not is_constructing
			if building != null:
				assign_button.disabled = (
					building.assigned_workers >= building.max_workers
					or settlement.available_population() <= 0
				)
				remove_button.disabled = building.assigned_workers <= 0
				demolish_button.disabled = false
			var barracks := building as Barracks
			train_button.visible = barracks != null
			if barracks != null:
				train_button.disabled = (
					not barracks.can_operate()
					or barracks.training_time_left > 0.0
					or settlement.militia < 1
					or not settlement.has_items({&"iron_kit": 1})
				)
	for key in caravan_controls:
		var controls: Dictionary = caravan_controls[key]
		var settlement: Settlement = settlements[key]
		var caravan_statuses: PackedStringArray = []
		for caravan in settlement.available_caravans:
			caravan_statuses.append("%s (%s)" % [caravan.name, caravan.unit_status()])
		var available: Label = controls["available"]
		available.text = "Available: " + (
			"none" if caravan_statuses.is_empty() else ", ".join(caravan_statuses)
		)
		(controls["deploy"] as Button).disabled = (
			settlement.available_population() < Settlement.CARAVAN_TRADERS_REQUIRED
		)
	var transit_statuses: PackedStringArray = []
	for node in get_tree().get_nodes_in_group("caravan_units"):
		var caravan := node as Caravan
		if caravan != null and caravan.is_in_transit:
			transit_statuses.append("%s • %s" % [caravan.name, caravan.unit_status()])
	in_transit_label.text = (
		"No caravans are in transit."
		if transit_statuses.is_empty()
		else "\n".join(transit_statuses)
	)


func _settlement_summary(settlement: Settlement) -> String:
	return "Population %d (%d available, %d building, %d working, %d away) • Militia %d • Soldiers %d\nOre %d • Ingots %d • Kits %d" % [
		settlement.population,
		settlement.available_population(),
		settlement.reserved_construction_workers,
		settlement.assigned_building_workers(),
		settlement.traders_away + settlement.guards_away,
		settlement.militia,
		settlement.soldiers,
		int(settlement.inventory[&"iron_ore"]),
		int(settlement.inventory[&"iron_ingot"]),
		int(settlement.inventory[&"iron_kit"]),
	]


func _add_button(parent: Node, title: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 32.0
	button.pressed.connect(callback)
	parent.add_child(button)


func _add_text(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.93, 0.92, 0.84))
	parent.add_child(label)
	return label


func _add_form_label(parent: Node, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 92.0
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.93, 0.92, 0.84))
	parent.add_child(label)
	return label


func _add_separator(parent: Node) -> void:
	parent.add_child(HSeparator.new())


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.12, 0.12, 0.94)
	style.border_color = Color(0.64, 0.55, 0.37, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style


func _add_box(box_name: String, box_position: Vector3, box_size: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = box_name
	var mesh := BoxMesh.new()
	mesh.size = box_size
	instance.mesh = mesh
	instance.position = box_position
	instance.material_override = _material(color)
	add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material


func _add_label_3d(text: String, label_position: Vector3, font_size: int) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = label_position
	label.font_size = font_size
	label.modulate = Color(0.98, 0.96, 0.87)
	label.outline_size = 8
	label.outline_modulate = Color(0.12, 0.15, 0.13, 0.95)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	add_child(label)
