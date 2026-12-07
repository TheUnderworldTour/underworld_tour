extends Control



func _ready() -> void:
	pass # Replace with function body.


func _process(delta: float) -> void:
	pass



func _on_start_game_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/map_scene.tscn")
	


func _on_leave_game_pressed() -> void:
	get_tree().quit()
