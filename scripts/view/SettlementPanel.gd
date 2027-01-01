extends VBoxContainer
class_name SettlementPanel

var campaign: CampaignState
var status_callback: Callable
var summary_label: Label
var slot_box: VBoxContainer
var slot_controls: Array[Dictionary] = []
var caravan_available: Label
var destination_select: OptionButton
var destination_ids: Array[StringName] = []
var item_select: OptionButton
var quantity: SpinBox
var deploy_button: Button
var result_label: Label
var built_for: StringName = &""


func bind(p_campaign: CampaignState, p_status_callback: Callable) -> void:
	campaign = p_campaign
	status_callback = p_status_callback
	_build_shell()
	rebuild()


func rebuild() -> void:
	if campaign == null:
		return
	var state := campaign.selected_settlement()
	if state == null:
		return
	built_for = state.id
	for child in slot_box.get_children():
		child.queue_free()
	slot_controls.clear()
	destination_ids.clear()
	destination_select.clear()
	for settlement_id in campaign.settlement_ids:
		if settlement_id == state.id:
			continue
		var other := campaign.settlement(settlement_id)
		destination_ids.append(settlement_id)
		destination_select.add_item(other.display_name if other != null else String(settlement_id))
	for slot_index in range(state.building_limit()):
		_add_slot_row(state, slot_index)
	refresh()


func refresh() -> void:
	if campaign == null:
		return
	var state := campaign.selected_settlement()
	if state == null:
		return
	if built_for != state.id or slot_controls.size() != state.building_limit():
		rebuild()
		return
	summary_label.text = _summary(state)
	for slot_index in range(slot_controls.size()):
		_refresh_slot(state, slot_index)
	var caravan_statuses: PackedStringArray = []
	for caravan_id in state.available_caravan_ids:
		var caravan := campaign.caravans.get(caravan_id) as CaravanState
		if caravan != null:
			caravan_statuses.append("%s (%s)" % [caravan.display_name, campaign.caravan_status(caravan)])
	caravan_available.text = "Available: " + (
		"none" if caravan_statuses.is_empty() else ", ".join(caravan_statuses)
	)
	deploy_button.disabled = state.available_population() < SettlementState.CARAVAN_TRADERS_REQUIRED


func _build_shell() -> void:
	summary_label = _add_text("", 13)
	_add_button("Raise militia (5 population)", _raise_militia)
	slot_box = VBoxContainer.new()
	slot_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(slot_box)
	_add_text("CARAVANS", 14)
	_add_text("Choose cargo, amount and destination. Deploy needs 1 free resident as a trader; that trader joins the destination on arrival. Empty caravans can be reused here.", 11)
	caravan_available = _add_text("Available: none", 12)
	var form := GridContainer.new()
	form.columns = 2
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(form)
	_add_form_label(form, "Destination")
	destination_select = OptionButton.new()
	destination_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_child(destination_select)
	_add_form_label(form, "Cargo")
	item_select = OptionButton.new()
	item_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item_id in campaign.catalog.cargo_item_ids:
		item_select.add_item(campaign.catalog.cargo_label(item_id))
	form.add_child(item_select)
	_add_form_label(form, "Amount")
	quantity = SpinBox.new()
	quantity.min_value = 1
	quantity.max_value = 100
	quantity.value = 5
	quantity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_child(quantity)
	deploy_button = Button.new()
	deploy_button.text = "Deploy Caravan"
	deploy_button.custom_minimum_size.y = 32.0
	deploy_button.pressed.connect(_deploy_caravan)
	add_child(deploy_button)
	result_label = _add_text("", 12)


func _add_slot_row(state: SettlementState, slot_index: int) -> void:
	var row := VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_box.add_child(row)
	var slot_label := _add_text_to(row, "Slot %d: Empty" % (slot_index + 1), 12)
	var controls_row := HBoxContainer.new()
	controls_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(controls_row)
	var options := OptionButton.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var building_ids := campaign.compatible_buildings(state.id)
	for building_id in building_ids:
		options.add_item(campaign.catalog.building_name(building_id))
	controls_row.add_child(options)
	var construct_button := Button.new()
	construct_button.text = "Construct"
	construct_button.pressed.connect(_start_construction.bind(slot_index, options, building_ids))
	controls_row.add_child(construct_button)
	var cancel_button := Button.new()
	cancel_button.text = "Cancel construction"
	cancel_button.pressed.connect(_cancel_construction.bind(slot_index))
	row.add_child(cancel_button)
	var worker_row := HBoxContainer.new()
	worker_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(worker_row)
	var assign_button := Button.new()
	assign_button.text = "Assign worker"
	assign_button.pressed.connect(_assign_worker.bind(slot_index))
	worker_row.add_child(assign_button)
	var remove_button := Button.new()
	remove_button.text = "Remove worker"
	remove_button.pressed.connect(_remove_worker.bind(slot_index))
	worker_row.add_child(remove_button)
	var demolish_button := Button.new()
	demolish_button.text = "Demolish"
	demolish_button.pressed.connect(_demolish.bind(slot_index))
	worker_row.add_child(demolish_button)
	var train_button := Button.new()
	train_button.text = "Train 1 soldier (1 militia + 1 kit)"
	train_button.pressed.connect(_train_soldier.bind(slot_index))
	row.add_child(train_button)
	slot_controls.append({
		"label": slot_label,
		"options": options,
		"building_ids": building_ids,
		"button": construct_button,
		"construct_row": controls_row,
		"cancel": cancel_button,
		"worker_row": worker_row,
		"assign": assign_button,
		"remove": remove_button,
		"demolish": demolish_button,
		"train": train_button,
	})


func _refresh_slot(state: SettlementState, slot_index: int) -> void:
	var slot_control: Dictionary = slot_controls[slot_index]
	var slot := state.slots[slot_index]
	var building := slot.building
	var is_empty := slot.is_empty()
	var is_constructing := slot.project != null
	(slot_control["label"] as Label).text = "Slot %d: %s" % [
		slot_index + 1,
		state.construction_status(slot_index, campaign.catalog),
	]
	(slot_control["construct_row"] as Control).visible = is_empty
	(slot_control["cancel"] as Button).visible = is_constructing
	(slot_control["worker_row"] as Control).visible = building != null
	(slot_control["options"] as OptionButton).disabled = not is_empty
	var construction_workers := 2
	if (slot_control["building_ids"] as Array).size() > 0:
		var first_id: StringName = (slot_control["building_ids"] as Array)[0]
		var first_def := campaign.catalog.building_definition(first_id)
		if first_def != null:
			construction_workers = first_def.construction_workers
	(slot_control["button"] as Button).disabled = (
		not is_empty
		or state.available_population() < construction_workers
		or (slot_control["options"] as OptionButton).item_count == 0
	)
	(slot_control["cancel"] as Button).disabled = not is_constructing
	if building != null:
		var building_def := campaign.catalog.building_definition(building.definition_id)
		(slot_control["assign"] as Button).disabled = (
			building_def == null
			or building.assigned_workers >= building_def.max_workers
			or state.available_population() <= 0
		)
		(slot_control["remove"] as Button).disabled = building.assigned_workers <= 0
	var building_def_for_train := campaign.catalog.building_definition(building.definition_id) if building != null else null
	var is_barracks := building_def_for_train != null and building_def_for_train.kind == BuildingDefinition.Kind.BARRACKS
	(slot_control["train"] as Button).visible = is_barracks
	if is_barracks:
		(slot_control["train"] as Button).disabled = (
			not building.can_operate(campaign.catalog)
			or building.training_time_left > 0.0
			or state.militia < 1
			or not state.has_items({&"iron_kit": 1})
		)


func _start_construction(slot_index: int, options: OptionButton, building_ids: Array[StringName]) -> void:
	var state := campaign.selected_settlement()
	if state == null or building_ids.is_empty():
		_set_status("This settlement has no compatible building types.")
		return
	var building_id := building_ids[options.selected]
	if campaign.begin_construction(state.id, slot_index, building_id):
		_set_status("%s began construction of %s." % [state.display_name, campaign.catalog.building_name(building_id)])
	else:
		var building_def := campaign.catalog.building_definition(building_id)
		var workers := building_def.construction_workers if building_def != null else 2
		_set_status("Construction needs an empty slot and %d available workers." % workers)


func _cancel_construction(slot_index: int) -> void:
	var state := campaign.selected_settlement()
	if state != null and campaign.cancel_construction(state.id, slot_index):
		_set_status("%s canceled construction in slot %d; builders returned to the free population." % [
			state.display_name,
			slot_index + 1,
		])
	else:
		_set_status("There is no construction to cancel in that slot.")


func _assign_worker(slot_index: int) -> void:
	var state := campaign.selected_settlement()
	var building := state.slot_building(slot_index) if state != null else null
	if building == null:
		_set_status("Construct a building in that slot before assigning workers.")
	elif campaign.assign_worker(state.id, slot_index):
		_set_status("One resident joined %s at %s." % [
			campaign.catalog.building_name(building.definition_id),
			state.display_name,
		])
	else:
		_set_status("%s has no available population to assign, or the building is full." % state.display_name)


func _remove_worker(slot_index: int) -> void:
	var state := campaign.selected_settlement()
	var building := state.slot_building(slot_index) if state != null else null
	if building == null:
		_set_status("There is no building in that slot to remove workers from.")
	elif campaign.remove_worker(state.id, slot_index):
		_set_status("One worker left %s and returned to %s's free population." % [
			campaign.catalog.building_name(building.definition_id),
			state.display_name,
		])
	else:
		_set_status("That building has no assigned workers to remove.")


func _demolish(slot_index: int) -> void:
	var state := campaign.selected_settlement()
	var building := state.slot_building(slot_index) if state != null else null
	var building_name := campaign.catalog.building_name(building.definition_id) if building != null else "building"
	if state != null and campaign.demolish_building(state.id, slot_index):
		_set_status("%s demolished %s; workers returned and unfinished work was refunded." % [
			state.display_name,
			building_name,
		])
	else:
		_set_status("There is no completed building to demolish in that slot.")


func _raise_militia() -> void:
	var state := campaign.selected_settlement()
	if state != null and campaign.raise_militia(state.id):
		_set_status("%s raised one militia (5 population)." % state.display_name)
	elif state != null:
		_set_status("%s needs 5 available population to raise militia." % state.display_name)


func _train_soldier(slot_index: int) -> void:
	var state := campaign.selected_settlement()
	var building := state.slot_building(slot_index) if state != null else null
	if building == null:
		_set_status("That slot has no Barracks to train soldiers.")
	elif campaign.start_soldier_training(state.id, slot_index):
		_set_status("Militia began soldier training at %s; one iron kit is committed." % state.display_name)
	elif not building.can_operate(campaign.catalog):
		_set_status("%s needs at least %d assigned workers before training." % [
			campaign.catalog.building_name(building.definition_id),
			building.required_workers(campaign.catalog),
		])
	else:
		_set_status("Soldier training needs available militia, one iron kit, and an idle staffed barracks.")


func _deploy_caravan() -> void:
	var state := campaign.selected_settlement()
	if state == null or destination_ids.is_empty():
		return
	var destination_id := destination_ids[destination_select.selected]
	var item_id := campaign.catalog.cargo_item_ids[item_select.selected]
	var amount := int(quantity.value)
	var caravan := campaign.deploy_caravan(state.id, destination_id, item_id, amount)
	var destination := campaign.settlement(destination_id)
	if caravan == null:
		if state.available_population() < SettlementState.CARAVAN_TRADERS_REQUIRED:
			result_label.text = "Need %d available resident to send as a trader." % SettlementState.CARAVAN_TRADERS_REQUIRED
			_set_status("%s has no free population for a caravan trader." % state.display_name)
		else:
			result_label.text = "Not enough %s to deploy %d." % [campaign.catalog.cargo_label(item_id).to_lower(), amount]
			_set_status("%s lacks the selected cargo batch." % state.display_name)
	else:
		result_label.text = "%s deployed to %s with %d %s and 1 trader." % [
			caravan.display_name,
			destination.display_name if destination != null else String(destination_id),
			amount,
			campaign.catalog.cargo_label(item_id).to_lower(),
		]
		_set_status(result_label.text)


func _summary(state: SettlementState) -> String:
	return "%s  •  %s\nPopulation %d (%d available, %d building, %d working, %d away) • Militia %d • Soldiers %d\nOre %d • Ingots %d • Kits %d\nBuilding slots: %d • Features: %s" % [
		state.display_name.to_upper(),
		String(state.settlement_type).to_upper(),
		state.population,
		state.available_population(),
		state.reserved_construction_workers,
		state.assigned_building_workers(),
		state.traders_away + state.guards_away,
		state.militia,
		state.soldiers,
		state.item_count(&"iron_ore"),
		state.item_count(&"iron_ingot"),
		state.item_count(&"iron_kit"),
		state.building_limit(),
		"iron veins" if state.location_features.has(&"iron_veins") else "none",
	]


func _set_status(text: String) -> void:
	if status_callback.is_valid():
		status_callback.call(text)


func _add_button(title: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 32.0
	button.pressed.connect(callback)
	add_child(button)


func _add_text(text: String, font_size: int) -> Label:
	return _add_text_to(self, text, font_size)


func _add_text_to(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.93, 0.92, 0.84))
	parent.add_child(label)
	return label


func _add_form_label(parent: Node, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 92.0
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.93, 0.92, 0.84))
	parent.add_child(label)
