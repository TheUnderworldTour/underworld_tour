extends CanvasLayer

var health: float = 0.0
var max_health: float = 1.0

func set_health(current: float, maximum: float) -> void:
	max_health = maxf(maximum, 1.0)
	health = clampf(current, 0.0, max_health)

	$HealthBar.max_value = max_health
	update_health_ui()

func update_health_ui() -> void:
	$HealthLabel.text = "Health: %.0f / %.0f" % [health, max_health]
	$HealthBar.value = health
