extends Node3D
class_name Caravan

var caravan_id: StringName


func _ready() -> void:
	add_to_group("caravan_units")
	var mesh_instance := get_node_or_null("Body") as MeshInstance3D
	if mesh_instance != null and mesh_instance.material_override != null:
		mesh_instance.material_override = mesh_instance.material_override.duplicate()


func bind(p_caravan_id: StringName) -> void:
	caravan_id = p_caravan_id
	name = String(p_caravan_id)


func sync_transit(campaign: CampaignState) -> void:
	var caravan := campaign.caravans.get(caravan_id) as CaravanState
	if caravan == null or not caravan.is_in_transit:
		return
	var source := campaign.settlement(caravan.source_id)
	var destination := campaign.settlement(caravan.destination_id)
	if source == null or destination == null:
		return
	global_position = source.position.lerp(destination.position, caravan.progress()) + Vector3.UP * 0.8
	_update_marker_color(true)


func sync_parked() -> void:
	_update_marker_color(false)


func _update_marker_color(loaded: bool) -> void:
	var mesh_instance := get_node_or_null("Body") as MeshInstance3D
	if mesh_instance == null:
		return
	var material := mesh_instance.material_override as StandardMaterial3D
	if material != null:
		material.albedo_color = Color(0.56, 0.32, 0.13) if loaded else Color(0.38, 0.32, 0.25)
