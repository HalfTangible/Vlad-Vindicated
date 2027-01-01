extends RefCounted
class_name FactionState

var id: StringName
var display_name: String
var province_ids: Array[StringName] = []


func to_dict() -> Dictionary:
	var provinces: Array[String] = []
	for province_id in province_ids:
		provinces.append(String(province_id))
	return {
		"id": String(id),
		"display_name": display_name,
		"province_ids": provinces,
	}


static func from_dict(data: Dictionary) -> FactionState:
	var faction := FactionState.new()
	faction.id = StringName(str(data.get("id", "")))
	faction.display_name = str(data.get("display_name", ""))
	for province_id in data.get("province_ids", []):
		faction.province_ids.append(StringName(str(province_id)))
	return faction
