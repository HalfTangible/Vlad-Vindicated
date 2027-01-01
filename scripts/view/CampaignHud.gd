extends CanvasLayer
class_name CampaignHud

var campaign: CampaignState
var settlement_panel: SettlementPanel
var clock_label: Label
var in_transit_label: Label
var status_label: Label
var settlement_list: VBoxContainer
var pause_button: Button
var selected_settlement_dirty := true
var settlement_list_dirty := true
var transit_dirty := true
var clock_dirty := true


func bind(p_campaign: CampaignState) -> void:
	campaign = p_campaign
	_build()
	_connect_campaign()
	refresh(true)


func set_status(text: String) -> void:
	if status_label != null:
		status_label.text = text


func refresh(force: bool = false) -> void:
	if campaign == null or clock_label == null:
		return
	if force or clock_dirty:
		var pause_text := "paused" if campaign.clock.paused else "x%.0f" % campaign.clock.speed
		clock_label.text = "Day %d • %.0fs • %s" % [
			campaign.clock.day(),
			campaign.clock.elapsed_seconds,
			pause_text,
		]
		pause_button.text = "Resume" if campaign.clock.paused else "Pause"
		clock_dirty = false
	if force or selected_settlement_dirty:
		settlement_panel.refresh()
		selected_settlement_dirty = false
	if force or settlement_list_dirty:
		_refresh_settlement_list()
		settlement_list_dirty = false
	if force or transit_dirty:
		_refresh_transit()
		transit_dirty = false


func mark_selected_dirty() -> void:
	selected_settlement_dirty = true


func mark_transit_dirty() -> void:
	transit_dirty = true


func mark_clock_dirty() -> void:
	clock_dirty = true


func _connect_campaign() -> void:
	campaign.inventory_changed.connect(_on_settlement_changed)
	campaign.population_changed.connect(_on_settlement_changed)
	campaign.construction_started.connect(_on_slot_changed)
	campaign.construction_canceled.connect(_on_slot_changed)
	campaign.construction_completed.connect(_on_construction_completed)
	campaign.building_demolished.connect(_on_slot_changed)
	campaign.building_staffed.connect(_on_staffed)
	campaign.training_changed.connect(_on_slot_changed)
	campaign.caravan_departed.connect(_on_caravan_changed)
	campaign.caravan_arrived.connect(_on_caravan_changed)
	campaign.clock_changed.connect(mark_clock_dirty)
	campaign.selection_changed.connect(_on_selection_changed)
	campaign.campaign_reloaded.connect(_on_campaign_reloaded)
	campaign.tick_completed.connect(_on_tick_completed)


func _on_settlement_changed(settlement_id: StringName) -> void:
	if settlement_id == campaign.selected_settlement_id:
		selected_settlement_dirty = true
	settlement_list_dirty = true


func _on_slot_changed(settlement_id: StringName, _slot_index: int) -> void:
	_on_settlement_changed(settlement_id)


func _on_construction_completed(settlement_id: StringName, _slot_index: int, _building_id: StringName) -> void:
	_on_settlement_changed(settlement_id)


func _on_staffed(settlement_id: StringName, _slot_index: int, _assigned_workers: int) -> void:
	_on_settlement_changed(settlement_id)


func _on_caravan_changed(_caravan_id: StringName) -> void:
	transit_dirty = true
	selected_settlement_dirty = true


func _on_selection_changed(_settlement_id: StringName) -> void:
	settlement_panel.rebuild()
	selected_settlement_dirty = true
	settlement_list_dirty = true


func _on_campaign_reloaded() -> void:
	settlement_panel.rebuild()
	refresh(true)


func _on_tick_completed() -> void:
	selected_settlement_dirty = true
	transit_dirty = true
	clock_dirty = true


func _build() -> void:
	var panel := PanelContainer.new()
	panel.name = "ManagementPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.02
	panel.anchor_bottom = 0.98
	panel.offset_left = -500.0
	panel.offset_right = -18.0
	panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 7)
	scroll.add_child(content)

	_add_text(content, "SETTLEMENTS & SUPPLY", 20)
	_add_text(content, "Select a settlement on the map or from the list. F5 saves, F9 loads, Space pauses.", 13)
	clock_label = _add_text(content, "Day 1", 14)
	var clock_row := HBoxContainer.new()
	content.add_child(clock_row)
	pause_button = _add_row_button(clock_row, "Pause", _toggle_pause)
	_add_row_button(clock_row, "1x", _set_speed.bind(1.0))
	_add_row_button(clock_row, "2x", _set_speed.bind(2.0))
	_add_row_button(clock_row, "3x", _set_speed.bind(3.0))
	var save_row := HBoxContainer.new()
	content.add_child(save_row)
	_add_row_button(save_row, "Save", _save_game)
	_add_row_button(save_row, "Load", _load_game)
	content.add_child(HSeparator.new())
	_add_text(content, "SETTLEMENTS", 15)
	settlement_list = VBoxContainer.new()
	content.add_child(settlement_list)
	content.add_child(HSeparator.new())
	settlement_panel = SettlementPanel.new()
	content.add_child(settlement_panel)
	settlement_panel.bind(campaign, set_status)
	content.add_child(HSeparator.new())
	_add_text(content, "CARAVANS IN TRANSIT", 17)
	in_transit_label = _add_text(content, "No caravans are in transit.", 12)
	content.add_child(HSeparator.new())
	_add_text(content, "PRODUCTION TIMES", 15)
	_add_text(content, "Mine: 1 ore per assigned miner / 4 sec • Smelt: 5 ore → 1 ingot / 5 sec at minimum staff • Forge: 1 ingot → 1 kit / 6 sec at minimum staff", 12)
	_add_text(content, "Extra workers speed recipe buildings and barracks. Caravans take 6 sec and 1 trader • Soldier training: 6 sec at minimum staff", 12)
	status_label = _add_text(content, "Construct buildings, then assign workers to each one.", 13)


func _refresh_settlement_list() -> void:
	if settlement_list == null:
		return
	for child in settlement_list.get_children():
		child.queue_free()
	for settlement_id in campaign.settlement_ids:
		var state := campaign.settlement(settlement_id)
		var button := Button.new()
		var selected := settlement_id == campaign.selected_settlement_id
		button.text = "%s%s • pop %d" % [
			"> " if selected else "",
			state.display_name,
			state.population,
		]
		button.pressed.connect(_select_settlement.bind(settlement_id))
		settlement_list.add_child(button)


func _refresh_transit() -> void:
	var transit_statuses: PackedStringArray = []
	var caravan_ids := campaign.caravans.keys()
	caravan_ids.sort()
	for caravan_id in caravan_ids:
		var caravan := campaign.caravans[caravan_id] as CaravanState
		if caravan != null and caravan.is_in_transit:
			transit_statuses.append("%s • %s" % [caravan.display_name, campaign.caravan_status(caravan)])
	in_transit_label.text = (
		"No caravans are in transit."
		if transit_statuses.is_empty()
		else "\n".join(transit_statuses)
	)


func _select_settlement(settlement_id: StringName) -> void:
	campaign.select_settlement(settlement_id)


func _toggle_pause() -> void:
	campaign.set_paused(not campaign.clock.paused)
	refresh(true)


func _set_speed(speed: float) -> void:
	campaign.set_speed(speed)
	if campaign.clock.paused:
		campaign.set_paused(false)
	refresh(true)


func _save_game() -> void:
	if SaveGame.save_campaign(campaign):
		set_status("Campaign saved.")
	else:
		set_status("Could not save the campaign.")


func _load_game() -> void:
	if SaveGame.load_campaign(campaign):
		set_status("Campaign loaded.")
	else:
		set_status("No save file found, or the save could not be loaded.")


func _add_row_button(parent: Node, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _add_text(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.93, 0.92, 0.84))
	parent.add_child(label)
	return label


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
