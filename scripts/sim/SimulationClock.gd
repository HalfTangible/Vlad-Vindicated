extends RefCounted
class_name SimulationClock

const SECONDS_PER_DAY := 60.0

var paused := false
var speed := 1.0
var elapsed_seconds := 0.0


func day() -> int:
	return 1 + int(elapsed_seconds / SECONDS_PER_DAY)


func scaled_delta(delta: float) -> float:
	if paused or speed <= 0.0:
		return 0.0
	return delta * speed


func advance(delta: float) -> float:
	var step := scaled_delta(delta)
	elapsed_seconds += step
	return step


func set_paused(value: bool) -> void:
	paused = value


func set_speed(value: float) -> void:
	speed = maxf(0.0, value)


func to_dict() -> Dictionary:
	return {
		"paused": paused,
		"speed": speed,
		"elapsed_seconds": elapsed_seconds,
	}


func from_dict(data: Dictionary) -> void:
	paused = bool(data.get("paused", false))
	speed = float(data.get("speed", 1.0))
	elapsed_seconds = float(data.get("elapsed_seconds", 0.0))
