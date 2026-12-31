extends Control

@onready var start_btn: Button = $vertical_container/bottom_box/start_btn
@onready var button_box: HBoxContainer = $vertical_container/button_box

@export var max_btn_size := Vector2(219,219)

signal send_char(char: String)

# Root node of this scene must be the Node3D CharacterPortrait
const PORTRAIT_SCENE := preload("res://scenes/character_portrait.tscn")

var characters: Array[String] = ["guitarist", "bassist", "drummer", "pianist"]
# Where each character's model origin (usually its feet) goes, in pixels
# from the button's top-left corner. Retune these: they used to be sprite origins.
var positions:=[
	Vector2(110, 440),
	Vector2(88, 390),
	Vector2(110,392),
	Vector2(88,320),
]
const CHAR_SIZE = .8 # 3D scale of the model, retune

const DIM := Color(.1,.1,.1)

# how far the viewport extends above the button, so characters can overhang it
const OVERHANG := 500.0
# camera settings for each button's private 3D view
const CAMERA_FOV := 30.0
const PORTRAIT_DEPTH := 5.0 # distance in front of the camera; larger = smaller characters
const LIFT_PX := 5.0 # how far a selected character hops up, in pixels

# group of buttons
var button_group := ButtonGroup.new()	

# Enviroment for ambient lighting
var _environment: Environment
const AMBIENT_COLOR:= Color("#404040")

func _add_option(char: String, pos: Vector2)-> Button:
	# create new button
	var button:= Button.new()
	button.custom_minimum_size = max_btn_size
	button.button_group = button_group
	button.toggle_mode = true
	
	button.name = char + "_button"
	
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.y = max_btn_size.y
	
	# The 3D view. It reaches OVERHANG pixels above the button and ends at the
	# button's bottom edge, and the rendered image can't draw outside its own
	# rect, so it also does the clipping that the old clipper node did.
	var view := SubViewportContainer.new()
	view.stretch = true # viewport size follows the container size
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE # clicks reach the button
	view.name = char + "_view"
	button.add_child(view)
	
	var viewport := SubViewport.new()
	viewport.own_world_3d = true # each button has its own world, no shared models
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.gui_disable_input = true
	view.add_child(viewport)

	
	var cam := Camera3D.new()
	cam.fov = CAMERA_FOV
	viewport.add_child(cam) # at the origin, looking down -Z
	
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30.0, -20.0, 0.0)
	light.shadow_enabled = true
	viewport.add_child(light)
	
	var world_environment := WorldEnvironment.new()
	world_environment.environment = _get_environment()
	viewport.add_child(world_environment)
	
	# create character portraits
	var c := PORTRAIT_SCENE.instantiate() as CharacterPortrait
	c.character_name = char # set before add_child so the model only loads once
	c.name = char + "_portrait"
	c.scale = Vector3.ONE * CHAR_SIZE
	viewport.add_child(c)
	button.set_meta("portrait", c)
	
	# emphasize char on selection (dim the whole rendered view, since there's no sprite)
	view.modulate = DIM if not button.button_pressed else Color.WHITE
	button.toggled.connect(func(pressed: bool):
		# stop any tween still running from a quick toggle
		var old = c.get_meta("tween", null)
		if old is Tween and old.is_valid():
			old.kill()
		
		var tween := create_tween().set_parallel(true)
		c.set_meta("tween", tween)
		
		# tween to absolute positions so repeated toggles can't drift
		var rest: Vector3 = c.get_meta("rest_pos")
		var lift: Vector3 = c.get_meta("lift")
		
		if pressed:
			view.modulate = Color.WHITE
			c.play_good()
			tween.tween_property(c, "scale", Vector3.ONE * CHAR_SIZE * 1.1, .1)
			tween.tween_property(c, "position", rest + lift, .1)
			if start_btn.disabled:
				start_btn.disabled = false
		else:
			view.modulate = DIM
			tween.tween_property(c, "scale", Vector3.ONE * CHAR_SIZE, .1)
			tween.tween_property(c, "position", rest, .1)
	)
	
	# adjust the view if the button changes size
	button.resized.connect(func():
		view.position = Vector2(0, -OVERHANG)
		view.size = Vector2(button.size.x, button.size.y + OVERHANG)
	)
	
	# the viewport's size decides how pixels map into the 3D world, so redo the
	# placement whenever it changes
	var screen_pos := pos + Vector2(0, OVERHANG) # relative to the top of the view
	viewport.size_changed.connect(func():
		_layout_portrait(c, cam, screen_pos, button.button_pressed)
	)
	
	button_box.add_child(button)
	
	# the camera has to be in the tree before it can project positions
	_layout_portrait(c, cam, screen_pos, button.button_pressed)
	return button

# place a portrait at a pixel position inside its viewport
func _layout_portrait(c: Node3D, cam: Camera3D, screen_pos: Vector2, selected: bool) -> void:
	var rest := cam.project_position(screen_pos, PORTRAIT_DEPTH)
	var lift := cam.project_position(screen_pos + Vector2(0, -LIFT_PX), PORTRAIT_DEPTH) - rest
	c.set_meta("rest_pos", rest)
	c.set_meta("lift", lift)
	c.position = rest + (lift if selected else Vector3.ZERO)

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

func _get_environment() -> Environment:
	if _environment == null:
		_environment = Environment.new()
		_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_environment.ambient_light_color = AMBIENT_COLOR
		_environment.ambient_light_energy = 1.0
	return _environment
