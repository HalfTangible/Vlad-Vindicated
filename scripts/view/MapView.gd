extends Node3D
class_name MapView

const MAP_SIZE := Vector3(64.0, 0.6, 48.0)

var campaign: CampaignState
var settlement_views: Dictionary = {}
var transit_caravan_views: Dictionary = {}
var settlement_labels: Dictionary = {}


func bind(p_campaign: CampaignState) -> void:
	campaign = p_campaign
	_create_environment()
	_create_map()
	_create_settlements()
	sync_from_state()


func sync_from_state() -> void:
	if campaign == null:
		return
	for settlement_id in settlement_views:
		(settlement_views[settlement_id] as Settlement).sync_from_state()
	_sync_transit_caravans()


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
	_draw_roads()


func _draw_roads() -> void:
	if campaign == null:
		return
	var drawn: Dictionary = {}
	for settlement_id in campaign.settlement_ids:
		for neighbor_id in campaign.roads.neighbors(settlement_id):
			var key := _road_key(settlement_id, neighbor_id)
			if drawn.has(key):
				continue
			drawn[key] = true
			var from_state := campaign.settlement(settlement_id)
			var to_state := campaign.settlement(neighbor_id)
			if from_state == null or to_state == null:
				continue
			_add_road(from_state.position, to_state.position)


func _create_settlements() -> void:
	for settlement_id in campaign.settlement_ids:
		var definition := campaign.catalog.settlement_definition(settlement_id)
		var state := campaign.settlement(settlement_id)
		if definition == null or state == null:
			continue
		var view := definition.visual_scene.instantiate() as Settlement
		add_child(view)
		view.bind(campaign, settlement_id)
		settlement_views[settlement_id] = view
		_add_label_3d(
			"%s\nChristian %s" % [state.display_name, String(state.settlement_type).capitalize()],
			state.position + Vector3(0.0, 3.5, -5.5),
			30
		)


func rebuild_from_campaign() -> void:
	for settlement_id in settlement_views:
		var view: Settlement = settlement_views[settlement_id]
		if view != null:
			view.queue_free()
	settlement_views.clear()
	for caravan_id in transit_caravan_views:
		var caravan_view: Caravan = transit_caravan_views[caravan_id]
		if caravan_view != null:
			caravan_view.queue_free()
	transit_caravan_views.clear()
	_create_settlements()
	sync_from_state()


func _sync_transit_caravans() -> void:
	var live: Dictionary = {}
	for caravan_id in campaign.caravans:
		var caravan := campaign.caravans[caravan_id] as CaravanState
		if caravan == null or not caravan.is_in_transit:
			continue
		live[caravan_id] = true
		var view: Caravan = transit_caravan_views.get(caravan_id)
		if view == null:
			view = load("res://scenes/units/Caravan.tscn").instantiate() as Caravan
			add_child(view)
			view.bind(caravan_id)
			transit_caravan_views[caravan_id] = view
		view.sync_transit(campaign)
	var stale: Array = []
	for caravan_id in transit_caravan_views:
		if not live.has(caravan_id):
			stale.append(caravan_id)
	for caravan_id in stale:
		var view: Caravan = transit_caravan_views[caravan_id]
		transit_caravan_views.erase(caravan_id)
		if view != null:
			view.queue_free()


func _add_road(from_position: Vector3, to_position: Vector3) -> void:
	var midpoint := (from_position + to_position) * 0.5
	var delta := to_position - from_position
	var length := Vector2(delta.x, delta.z).length()
	var road := _add_box("Road", Vector3(midpoint.x, -0.12, midpoint.z), Vector3(length, 0.08, 0.7), Color(0.45, 0.4, 0.3))
	road.rotation.y = atan2(delta.x, delta.z)


func _road_key(a: StringName, b: StringName) -> String:
	var left := String(a)
	var right := String(b)
	return left + "|" + right if left < right else right + "|" + left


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
