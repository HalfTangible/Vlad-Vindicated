extends Node3D
class_name Caravan

var source: Settlement
var destination: Settlement
var current_settlement: Settlement
var item_id: StringName
var cargo_quantity := 0
var travel_seconds := 6.0
var travel_time_left := 0.0
var is_in_transit := false
var trader_count := 0
var guard_count := 0
var _origin_position := Vector3.ZERO
var _destination_position := Vector3.ZERO


func _ready() -> void:
	add_to_group("caravan_units")
	var mesh_instance := get_node_or_null("Body") as MeshInstance3D
	if mesh_instance != null and mesh_instance.material_override != null:
		mesh_instance.material_override = mesh_instance.material_override.duplicate()


func begin_trip(
	p_source: Settlement,
	p_destination: Settlement,
	p_item_id: StringName,
	p_cargo_quantity: int,
	p_travel_seconds: float,
	p_trader_count: int = 1,
	p_guard_count: int = 0
) -> bool:
	if is_in_transit or cargo_quantity != 0 or p_source == null or p_destination == null:
		return false
	if current_settlement != null and current_settlement != p_source:
		return false
	if p_cargo_quantity <= 0 or p_travel_seconds <= 0.0 or p_trader_count < 1 or p_guard_count < 0:
		return false
	source = p_source
	destination = p_destination
	item_id = p_item_id
	cargo_quantity = p_cargo_quantity
	travel_seconds = p_travel_seconds
	travel_time_left = travel_seconds
	trader_count = p_trader_count
	guard_count = p_guard_count
	_origin_position = source.global_position
	_destination_position = destination.global_position
	global_position = _origin_position + Vector3.UP * 0.8
	is_in_transit = true
	_update_marker_color()
	return true


func _process(delta: float) -> void:
	if not is_in_transit:
		return
	travel_time_left = maxf(0.0, travel_time_left - delta)
	var progress := 1.0 - travel_time_left / travel_seconds
	global_position = _origin_position.lerp(_destination_position, progress) + Vector3.UP * 0.8
	if travel_time_left > 0.0:
		return
	destination.add_item(item_id, cargo_quantity)
	cargo_quantity = 0
	is_in_transit = false
	current_settlement = destination
	if source != null:
		source.complete_outbound_crew(trader_count, guard_count)
	destination.receive_immigrant_crew(trader_count, guard_count)
	trader_count = 0
	guard_count = 0
	destination.receive_caravan(self)
	_update_marker_color()


func unit_status() -> String:
	if is_in_transit:
		var crew := "%d trader" % trader_count
		if trader_count != 1:
			crew = "%d traders" % trader_count
		if guard_count > 0:
			crew += ", %d guards" % guard_count
		return "%s → %s • %d %s • %s • %.1fs" % [
			source.display_name,
			destination.display_name,
			cargo_quantity,
			_item_name(item_id),
			crew,
			travel_time_left,
		]
	if current_settlement != null:
		return "Empty at %s" % current_settlement.display_name
	return "Not deployed"


func _update_marker_color() -> void:
	var mesh_instance := get_node_or_null("Body") as MeshInstance3D
	if mesh_instance == null:
		return
	var material := mesh_instance.material_override as StandardMaterial3D
	if material != null:
		material.albedo_color = Color(0.56, 0.32, 0.13) if cargo_quantity > 0 else Color(0.38, 0.32, 0.25)


func _item_name(item: StringName) -> String:
	match item:
		&"iron_ore":
			return "iron ore"
		&"iron_ingot":
			return "iron ingots"
		&"iron_kit":
			return "iron kits"
		_:
			return String(item)
