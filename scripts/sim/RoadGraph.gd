extends RefCounted
class_name RoadGraph

const DEFAULT_TRAVEL_SECONDS := 6.0

var edges: Dictionary = {}


func add_road(from_id: StringName, to_id: StringName, distance: float, travel_seconds: float = DEFAULT_TRAVEL_SECONDS) -> void:
	_set_edge(from_id, to_id, distance, travel_seconds)
	_set_edge(to_id, from_id, distance, travel_seconds)


func has_road(from_id: StringName, to_id: StringName) -> bool:
	return edges.has(_key(from_id, to_id))


func distance(from_id: StringName, to_id: StringName) -> float:
	var edge: Dictionary = edges.get(_key(from_id, to_id), {})
	return float(edge.get("distance", 0.0))


func travel_seconds(from_id: StringName, to_id: StringName) -> float:
	var edge: Dictionary = edges.get(_key(from_id, to_id), {})
	if edge.is_empty():
		return DEFAULT_TRAVEL_SECONDS
	return float(edge.get("travel_seconds", DEFAULT_TRAVEL_SECONDS))


func neighbors(settlement_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for key in edges:
		var parts := String(key).split(">")
		if parts.size() == 2 and StringName(parts[0]) == settlement_id:
			result.append(StringName(parts[1]))
	return result


func to_dict() -> Dictionary:
	var serialized := {}
	for key in edges:
		serialized[String(key)] = edges[key]
	return serialized


func from_dict(data: Dictionary) -> void:
	edges.clear()
	for key in data:
		edges[StringName(key)] = data[key]


func _set_edge(from_id: StringName, to_id: StringName, distance: float, travel_seconds: float) -> void:
	edges[_key(from_id, to_id)] = {
		"distance": distance,
		"travel_seconds": travel_seconds,
	}


func _key(from_id: StringName, to_id: StringName) -> StringName:
	return StringName("%s>%s" % [String(from_id), String(to_id)])


static func create_prototype(catalog: GameCatalog) -> RoadGraph:
	var graph := RoadGraph.new()
	var ids: Array[StringName] = catalog.settlement_ids
	for i in range(ids.size()):
		for j in range(i + 1, ids.size()):
			var from_def := catalog.settlement_definition(ids[i])
			var to_def := catalog.settlement_definition(ids[j])
			if from_def == null or to_def == null:
				continue
			graph.add_road(ids[i], ids[j], from_def.position.distance_to(to_def.position), DEFAULT_TRAVEL_SECONDS)
	return graph
