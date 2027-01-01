extends Camera3D
class_name WorldCamera

signal settlement_clicked(settlement_id: StringName)

var campaign: CampaignState


func setup() -> void:
	position = Vector3(0.0, 40.0, 48.0)
	rotation_degrees = Vector3(-42.0, 0.0, 0.0)
	fov = 50.0
	current = true


func bind(p_campaign: CampaignState) -> void:
	campaign = p_campaign


func _unhandled_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse == null or not mouse.pressed or mouse.button_index != MOUSE_BUTTON_LEFT:
		return
	var settlement_id := pick_settlement(mouse.position)
	if settlement_id != &"":
		settlement_clicked.emit(settlement_id)


func pick_settlement(screen_position: Vector2) -> StringName:
	if campaign == null:
		return &""
	var origin := project_ray_origin(screen_position)
	var direction := project_ray_normal(screen_position)
	var best_id: StringName = &""
	var best_distance := 8.0
	for settlement_id in campaign.settlement_ids:
		var state := campaign.settlement(settlement_id)
		if state == null:
			continue
		var to_settlement := state.position - origin
		var projection := to_settlement.dot(direction)
		if projection < 0.0:
			continue
		var closest := origin + direction * projection
		var distance := closest.distance_to(state.position)
		if distance < best_distance:
			best_distance = distance
			best_id = settlement_id
	return best_id
