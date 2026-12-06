extends CanvasLayer

const PLAYER_HEALTH = 100
var health = PLAYER_HEALTH

func _ready() -> void: 
	update_health_ui()
	$HealthBar.max_value = PLAYER_HEALTH
	
func update_health_ui(): 
	set_health_label()
	set_health_bar()

func set_health_label() -> void: 
	$HealthLabel.text = "Health: %s" % health

func set_health_bar() -> void:
	$HealthBar.value = health

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		damage ()
		
func damage() -> void: 
	health -= 1
	if health < 0: 
		health = PLAYER_HEALTH
	update_health_ui()
