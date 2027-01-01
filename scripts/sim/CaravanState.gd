extends RefCounted
class_name CaravanState

var id: StringName
var display_name: String = "Caravan"
var source_id: StringName = &""
var destination_id: StringName = &""
var current_settlement_id: StringName = &""
var item_id: StringName = &""
var cargo_quantity := 0
var travel_seconds := 6.0
var travel_time_left := 0.0
var is_in_transit := false
var trader_count := 0
var guard_count := 0


func progress() -> float:
	if not is_in_transit or travel_seconds <= 0.0:
		return 1.0
	return 1.0 - travel_time_left / travel_seconds


func to_dict() -> Dictionary:
	return {
		"id": String(id),
		"display_name": display_name,
		"source_id": String(source_id),
		"destination_id": String(destination_id),
		"current_settlement_id": String(current_settlement_id),
		"item_id": String(item_id),
		"cargo_quantity": cargo_quantity,
		"travel_seconds": travel_seconds,
		"travel_time_left": travel_time_left,
		"is_in_transit": is_in_transit,
		"trader_count": trader_count,
		"guard_count": guard_count,
	}


static func from_dict(data: Dictionary) -> CaravanState:
	var caravan := CaravanState.new()
	caravan.id = StringName(str(data.get("id", "")))
	caravan.display_name = str(data.get("display_name", "Caravan"))
	caravan.source_id = StringName(str(data.get("source_id", "")))
	caravan.destination_id = StringName(str(data.get("destination_id", "")))
	caravan.current_settlement_id = StringName(str(data.get("current_settlement_id", "")))
	caravan.item_id = StringName(str(data.get("item_id", "")))
	caravan.cargo_quantity = int(data.get("cargo_quantity", 0))
	caravan.travel_seconds = float(data.get("travel_seconds", 6.0))
	caravan.travel_time_left = float(data.get("travel_time_left", 0.0))
	caravan.is_in_transit = bool(data.get("is_in_transit", false))
	caravan.trader_count = int(data.get("trader_count", 0))
	caravan.guard_count = int(data.get("guard_count", 0))
	return caravan
