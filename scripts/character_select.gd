extends Control

@onready var start_btn: Button = $vertical_container/bottom_box/start_btn
@onready var button_box: HBoxContainer = $vertical_container/button_box

@export var max_btn_size := Vector2(219,219)

signal send_char(char: String)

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

func _add_option(char: String, pos: Vector2)-> Button:
	# create new button
	var button:= Button.new()
	button.custom_minimum_size = max_btn_size
	button.button_group = button_group
	button.toggle_mode = true
	
	button.name = char + "_button"
	
	#button.clip_contents = true
	
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.y = max_btn_size.y
	
	# create clip at bottom of button
	var clipper := Control.new()
	clipper.clip_contents = true
	clipper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	const OVERHANG := 500.0
	button.add_child(clipper)
	
	clipper.name = char + "_clipper"
	
	# create character portraits
	var c = PORTRAIT_SCENE.instantiate()
	c.character_name = char
	c.scale = Vector2(CHAR_SIZE,CHAR_SIZE)
	c.position = pos
	
	c.name = char + "_portrait"
	button.set_meta("portrait", c)
	
	clipper.add_child(c)
	
	# emphasize char on selection
	var sprite: Sprite2D = c.get_node("Portrait")
	sprite.modulate = DIM if not button.button_pressed else Color.WHITE
	button.toggled.connect(func(pressed: bool):
		var tween = create_tween()
		if pressed:
			sprite.modulate = Color.WHITE 
			c.play_good()
			tween.tween_property(c,"scale",Vector2(CHAR_SIZE * 1.1, CHAR_SIZE * 1.1),.1)
			tween.tween_property(c,"position",c.position + Vector2(0,-5),.1)
			if start_btn.disabled:
				start_btn.disabled = false
		else:
			sprite.modulate =  DIM
			tween.tween_property(c,"scale",Vector2(CHAR_SIZE, CHAR_SIZE),.1)
			tween.tween_property(c,"position",c.position + Vector2(0,5),.1)
	)
	
	# adjust clipper if button changes size
	button.resized.connect(func():
		clipper.position = Vector2(0, -OVERHANG)
		clipper.size = Vector2(button.size.x, button.size.y +OVERHANG)
	)
	
	# adjust character position to be centered
	c.position = pos + Vector2(0, OVERHANG)
	
	button_box.add_child(button)
	return button

func _update_max_width():
	var count := button_box.get_child_count()
	var sep := button_box.get_theme_constant("separation")
	var max_total:= max_btn_size.x * count + sep * (count - 1)
	
	var parent_width: float = button_box.get_parent_control().size.x
	button_box.custom_minimum_size.x=0
	button_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button_box.size.x = min(parent_width, max_total)

func _all_play():
	for b in button_group.get_buttons():
		var p := b.get_meta("portrait") as CharacterPortrait
		p.play_good()
	

func _on_start_pressed():
	var selected: BaseButton = button_group.get_pressed_button()
	if selected == null:
		return
	var portrait = selected.get_meta("portrait")
	send_char.emit(portrait.character_name)

func _ready():
	for b in button_box.get_children(): # clear visualizers
		button_box.remove_child(b)
		b.queue_free()
		
	for i in characters.size():
		_add_option(characters[i], positions[i])
		
	start_btn.pressed.connect(_on_start_pressed)
	
	_update_max_width()
