extends Node3D

var campaign: CampaignState
var map_view: MapView
var world_camera: WorldCamera
var hud: CampaignHud


func _ready() -> void:
	campaign = CampaignState.create_prototype()
	map_view = MapView.new()
	map_view.name = "MapView"
	add_child(map_view)
	map_view.bind(campaign)

	world_camera = WorldCamera.new()
	world_camera.name = "WorldCamera"
	add_child(world_camera)
	world_camera.setup()
	world_camera.bind(campaign)
	world_camera.settlement_clicked.connect(_on_settlement_clicked)

	hud = CampaignHud.new()
	hud.name = "Interface"
	add_child(hud)
	hud.bind(campaign)

	campaign.campaign_reloaded.connect(_on_campaign_reloaded)
	campaign.construction_completed.connect(_on_world_changed)
	campaign.building_demolished.connect(_on_slot_world_changed)
	campaign.caravan_departed.connect(_on_caravan_world_changed)
	campaign.caravan_arrived.connect(_on_caravan_world_changed)
	campaign.population_changed.connect(_on_world_changed_id)
	campaign.tick_completed.connect(_on_tick_completed)


func _process(delta: float) -> void:
	campaign.advance(delta)
	map_view.sync_from_state()
	hud.refresh()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_SPACE:
			campaign.set_paused(not campaign.clock.paused)
			hud.refresh(true)
		KEY_F5:
			if SaveGame.save_campaign(campaign):
				hud.set_status("Campaign saved.")
			else:
				hud.set_status("Could not save the campaign.")
		KEY_F9:
			if SaveGame.load_campaign(campaign):
				hud.set_status("Campaign loaded.")
			else:
				hud.set_status("No save file found, or the save could not be loaded.")


func _on_settlement_clicked(settlement_id: StringName) -> void:
	campaign.select_settlement(settlement_id)


func _on_campaign_reloaded() -> void:
	map_view.sync_from_state()
	hud.refresh(true)


func _on_world_changed(_settlement_id: StringName, _slot_index: int = -1, _building_id: StringName = &"") -> void:
	map_view.sync_from_state()


func _on_world_changed_id(_settlement_id: StringName) -> void:
	map_view.sync_from_state()


func _on_slot_world_changed(_settlement_id: StringName, _slot_index: int) -> void:
	map_view.sync_from_state()


func _on_caravan_world_changed(_caravan_id: StringName) -> void:
	map_view.sync_from_state()


func _on_tick_completed() -> void:
	map_view.sync_from_state()
