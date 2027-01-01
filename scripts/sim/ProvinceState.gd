extends RefCounted
class_name ProvinceState

var id: StringName
var display_name: String
var faction_id: StringName
var settlement_ids: Array[StringName] = []


func to_dict() -> Dictionary:
	var settlements: Array[String] = []
	for settlement_id in settlement_ids:
		settlements.append(String(settlement_id))
	return {
		"id": String(id),
		"display_name": display_name,
		"faction_id": String(faction_id),
		"settlement_ids": settlements,
	}


static func from_dict(data: Dictionary) -> ProvinceState:
	var province := ProvinceState.new()
	province.id = StringName(str(data.get("id", "")))
	province.display_name = str(data.get("display_name", ""))
	province.faction_id = StringName(str(data.get("faction_id", "")))
	for settlement_id in data.get("settlement_ids", []):
		province.settlement_ids.append(StringName(str(settlement_id)))
	return province
