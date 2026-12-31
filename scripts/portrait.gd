class_name CharacterPortrait
extends Node3D

# Import keys
const IDLE_KEY := "idle"
const BAD_KEY := "bad"
const GOOD_KEY := "good"
const MODEL_ENTENSIONS := ["glb","gltf","tscn","scn"]

# Model variables
var model_root: Node3D
var model_instance: Node
var anim: AnimationPlayer

@export var character_name: String = "bassist":
	set(value):
		character_name = value
		if is_node_ready():
			_reload()

func _get_portrait_root() -> String:
	return "res://assets/character_models/"
	
var portrait_folder: String:
	get:
		return _get_portrait_root() + character_name + "/"

# anim lists to pick from
var idle_anims: Array[StringName] = []
var good_anims: Array[StringName] = []
var bad_anims: Array[StringName] = []
# maybe set looping anim for hold, that terminates with god or bad

# Current state tracker
var current_anim: StringName = &""
var state_version:=0

# Animation variables
@export var blend_time := 0.15
# if multiple idle animations, set true, else loop first
@export var cycle_idle_on_beat := false

var bpm := 195
var state_timer = (60.0/bpm) * 0.25
# Idle Tracker
var idle_timer := 0.0
var idle_index := 0
@export var hold_frame_time = 0.0
var holding := false
var hold_timer := 0.0
var hold_index := 0

# Where we dropping boys
func _ready() -> void:
	randomize()
	model_root = get_node_or_null("Model") as Node3D
	if model_root == null:
		model_root = Node3D.new()
		model_root.name = "Model"
		add_child(model_root)
	_load_characters()
	_show_idle()

# Find the path to the model
func _find_model_path() -> String:
	# open that baby up (that baby = portrait folder)
	var dir:= DirAccess.open(portrait_folder)
	if dir == null:
		push_error("Could not open model folder: " + portrait_folder)
		return ""
	
	# find all files in the folder
	var files: Array[String] = []
	for f in dir.get_files():
		var clean := f.trim_suffix(".import").trim_suffix(".remap")
		if clean.get_extension() in MODEL_ENTENSIONS and not files.has(clean):
			files.append(clean)
	files.sort()
	
	# no models in folder
	if files.is_empty():
		push_error("No valid model files in: " + portrait_folder)
		return ""
	
	# find file with character name
	for f in files:
		if f.get_basename().contains(character_name):
			return portrait_folder.path_join(f)
	
	return portrait_folder.path_join(files[0]) # if no file with cahracter name, just grab first and pray

# load character models into scene
func _load_characters() -> void:	
	# clear up old animations
	idle_anims.clear()
	bad_anims.clear()
	good_anims.clear()
	current_anim = &""
	
	# if model instance is something, reduce to nothing
	if model_instance != null:
		model_root.remove_child(model_instance)
		model_instance.queue_free()
		model_instance = null
		anim = null
		
	# grab model path
	var path := _find_model_path()
	if path == "":
		return
		
	# grab model
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Failed ot load model: " + path)
		return
	
	# add to tree
	model_instance = scene.instantiate()
	model_root.add_child(model_instance)
	
	# locate model's animation tree
	var players := model_instance.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_error("Model has no animation player: " + path)
		return
	anim = players[0] as AnimationPlayer
	anim.animation_finished.connect(_on_animation_finished)
	
	# find list of animations and assign to proper pools
	var names: PackedStringArray = anim.get_animation_list()
	names.sort()
	for n in names:
		var lower := n.to_lower()
		if lower == "reset":
			continue
		var animation:= anim.get_animation(n)
		if IDLE_KEY in lower:
			animation.loop_mode = Animation.LOOP_LINEAR
			idle_anims.append(StringName(n))
		elif GOOD_KEY in lower:
			animation.loop_mode = Animation.LOOP_NONE
			good_anims.append(StringName(n))
		elif BAD_KEY in lower:
			animation.loop_mode = Animation.LOOP_NONE
			bad_anims.append(StringName(n))
	
	# make sure there are idle anims
	if idle_anims.is_empty():
		push_error("No idle animations found (names containing %s) in %s" % [IDLE_KEY,path])	

# Reload scene
func _reload()-> void:
	holding = false
	state_version += 1
	idle_timer = 0.0
	idle_index = 0
	_load_characters()
	_show_idle()

# Update internal bpm
func set_bpm(new_bpm: int)-> void:
	bpm = new_bpm
	state_timer = (60.0/bpm) * 0.25

# Set to idle state
func _show_idle()-> void:
	if idle_anims.size() > 0:
		_show(idle_anims[0])

# Set to provided anim
func _show(anim_name: StringName)-> void:
	if anim == null or anim_name == &"":
		return
	current_anim = anim_name
	if anim.is_playing() and anim.current_animation == String(anim_name):
		if not _is_idle(anim_name):
			anim.seek(0.0, true)
		return
	anim.play(anim_name, blend_time) # play animation, blending from previous state
	
# check if animation is idle
func _is_idle(anim:StringName)-> bool:
	return anim in idle_anims
	
func set_state(anim_name: StringName, duration: float = -1.0)->void:
	if anim == null or anim_name == &"" or holding: # invalid clip or in hold state
		return
		
	state_version += 1
	var current_version := state_version
	_show(anim_name)
	
	if _is_idle(anim_name):
		idle_timer = 0.0
		idle_index = idle_anims.find(anim_name)
		return
	
	var actual_duration := duration if duration >= 0.0 else anim.get_animation(anim_name).length
	
	await get_tree().create_timer(actual_duration).timeout
	
	if current_version == state_version and idle_anims.size() > 0:
		_show(idle_anims[0])

# grab a random pose from the passed pool
func _pick_random(pool: Array[StringName]) -> StringName:
	if pool.is_empty():
		return &""
	if pool.size()==1:
		return pool[0]
	
	var pick := pool[randi() % pool.size()]
	while pick == current_anim:
		pick = pool[randi() % pool.size()]
	
	return pick

# play a random good animation
func play_good()-> void:
	set_state(_pick_random(good_anims))

# play a random bad animation	
func play_bad()-> void:
	var pick = _pick_random(bad_anims)
	if pick == &"":
		return
	if holding: # flash bad during hold
		_show(pick)
		hold_timer = 0.0
		return
	set_state(pick)

# play a loop while holding
func start_hold() -> void:
	if holding or good_anims.is_empty():
		return
	
	holding = true
	state_version += 1
	hold_timer = 0.0
	hold_index = randi() % good_anims.size()
	_show(good_anims[hold_index])

# is what it says
func stop_hold()-> void:
	if not holding:
		return
	holding = false
	state_version +=1
	idle_timer = 0.0
	idle_index = 0
	_show_idle()

# on/off for hold notes
func set_holding(val: bool)-> void:
	if val:
		start_hold()
	else:
		stop_hold()

# cycle through idle animations
func _next_hold_anim()-> void:
	hold_timer = 0.0
	hold_index = (hold_index +1) % good_anims.size()
	_show(good_anims[hold_index])

# flash good
func _update_hold(delta:float)-> void:
	if hold_frame_time <= 0.0 or good_anims.size() <2:
		return
	hold_timer += delta
	if hold_timer >= hold_frame_time:
		_next_hold_anim()

# finished flashing, continue with hold
func _on_animation_finished(_anim_name: StringName)-> void:
	if holding and not good_anims.is_empty():
		_next_hold_anim()

func _process(delta: float)-> void:
	if holding:
		_update_hold(delta)
		return
		
	if not cycle_idle_on_beat or idle_anims.size() < 2:
		return
		
	idle_timer += delta
	var beat_interval = state_timer * 4
	
	if idle_timer >= beat_interval:
		idle_timer -= beat_interval
		if _is_idle(current_anim):
			idle_index = (idle_index + 1) % idle_anims.size()
			set_state(idle_anims[idle_index])
