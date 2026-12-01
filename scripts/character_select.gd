extends Control

@onready var start_btn: Button = $VBoxContainer/start_btn
@onready var button_box: HBoxContainer = $VBoxContainer/button_box

@export var max_btn_size := Vector2(219,219)

const PORTRAIT_SCENE := preload("res://scenes/character_portrait.tscn")

var characters: Array[String] = ["guitarist", "bassist", "drummer", "pianist"]
var positions:=[
	Vector2(110, 220),
	Vector2(88, 195),
	Vector2(88,196),
	Vector2(88,114),
]
const CHAR_SIZE = .8

const DIM := Color(.1,.1,.1)
	
var button_group := ButtonGroup.new()	

func _add_option(text: String, pos: Vector2)-> Button:
	var button:= Button.new()
	button.custom_minimum_size = max_btn_size
	button.button_group = button_group
	button.toggle_mode = true
	button.clip_contents = true
	
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.y = max_btn_size.y
	
	var c = PORTRAIT_SCENE.instantiate()
	c.character_name = text
	c.scale = Vector2(CHAR_SIZE,CHAR_SIZE)
	c.position = pos
	
	var sprite: Sprite2D = c.get_node("Portrait")
	sprite.modulate = DIM if not button.button_pressed else Color.WHITE
	button.toggled.connect(func(pressed: bool):
		sprite.modulate = Color.WHITE if pressed else DIM
	)
	
	button.add_child(c)
	
	button_box.add_child(button)
	return button
	
func _update_max_width():
	var count := button_box.get_child_count()
	var sep := button_box.get_theme_constant("separation")
	var max_total:= max_btn_size.x * count + sep * count * (count - 1)
	
	var parent_width: float = button_box.get_parent_control().size.x
	button_box.custom_minimum_size.x=0
	button_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button_box.size.x = min(parent_width, max_total)


	
func _ready():
	for b in button_box.get_children(): # clear visualizers
		b.queue_free()
		
	for i in characters.size():
		_add_option(characters[i], positions[i])
		
	_update_max_width()
