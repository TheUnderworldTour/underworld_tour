extends Node

const BATTLE_SCENE := "res://scenes/battle.tscn"

# Where the 3D portraits live, relative to the battle scene's root node.
const VIEWPORT_PATH := "SubViewportContainer/SubViewport"

# Position + Scale of active portrait
const ACTIVE_POS := Vector3(-.6,.5,-0.5)
const ACTIVE_SCALE := 0.4

# Benched player positioning
var BENCH_POS := Vector3(.6,0.5,-1.0)
const BENCH_START_Y := .57
const BENCH_SPACING_Y := 0.15
const BENCH_SPACING_Z := -0.20
const BENCH_OFFEST_X := 0.1 # stagger left and right
const BENCH_SCALE := 0.35 

# Enemy positiioning
var ENEMY_POS := Vector3(0,1.2,-.5)
const ENEMY_SPACING_X := .3
const ENEMY_SCALE := .2

# Pool of all characters/enemies (should match file name exactly eg pianist.glb)
var characters: Array[String] = ["pianist", "bassist", "drummer", "guitarist"]
var enemy_pool: Array[String] = ["skeleton1", "skeleton2"]

# note the active player to select in rhythm core
var active_player := "guitarist"
# enemies to be placed in the field
var active_enemies: Array[String] = []
# enemies that have actually been placed in the field
var _spawned_enemies: Array[EnemyPortrait] = []
# coutns of all enemy types for naming
var _enemy_counts := {}

# set active player in rhythm core
func set_active_player(player:String)-> void:
	# not recognized player
	if player not in characters:
		push_warning("Unknown Player: "+ player)
		return
	active_player = player
	# grab rhythm core from the combat scene
	var core := _get_rhythm_scene(_get_combat_scene())
	# reapply player layout with updated active player
	if core:
		_apply_player_layout(core)

# update active enemies and reapply player layout
func set_enemies(enemies: Array[String])-> void:
	active_enemies = enemies
	# if the combat scene is real
	if _get_combat_scene():
		_apply_enemies()

# pick a random set of enemies
func pick_random_enemies(count:int)-> Array[String]:
	randomize()
	
	var selection : Array[String]
	
	for i in range(count):
		var max_index = len(enemy_pool)-1
		selection.append(enemy_pool[randi_range(0,max_index)])
	
	return selection

# begin combat scene
func init_combat() -> Error:
	# change tree to battle scene
	var tree := get_tree()
	var old := tree.current_scene
	var err := tree.change_scene_to_file(BATTLE_SCENE)
	# return err if failure
	if err != OK:
		return err
	
	# clear test items
	GameState.clear_sandbox_loadout()

	# wait for the tree to update to battle scene
	while tree.current_scene == old or tree.current_scene == null:
		await tree.process_frame
	
	# fetch combat scene
	var scene:= _get_combat_scene()
	if scene == null:
		return ERR_CANT_CREATE
	
	# fetch rhythm core
	var core := _get_rhythm_scene(scene)
	
	# apply player and enemies
	_apply_player_layout(core)
	_apply_enemies()
	return OK	

# grab combat scene
func _get_combat_scene() -> Battle:
	# get tree of current scene
	var s:= get_tree().current_scene
	# if scene is real and is a battle scene
	if s and s.scene_file_path == BATTLE_SCENE:
		return s as Battle
	return null

# get the rhythm core from the battle scene
func _get_rhythm_scene(scene: Battle) -> RhythmCore:
	# if the scne is real
	if scene == null:
		return null
	# find its rhythm core
	return scene.get_node_or_null("RhythmCore") as RhythmCore

# the SubViewport that holds the 3D portraits (players and enemies)
func _get_portrait_viewport() -> SubViewport:
	# get scene and rhythm core
	var combat_scene = _get_combat_scene()
	var rhythm_core := _get_rhythm_scene(combat_scene)
	# if scene is real
	if rhythm_core == null:
		return null
	# find the viewport
	return rhythm_core.get_node_or_null(VIEWPORT_PATH) as SubViewport

# set player layout in rhythm core
func _apply_player_layout(core:RhythmCore) -> void:
	# find the viewport
	var viewport := _get_portrait_viewport()
	if viewport == null:
		push_warning("Missing portrait SubViewport at: " + VIEWPORT_PATH)
		return
	
	# keep track of the stack of benched characters
	var bench_index := 0
	# iterate through all valid characters
	for c in characters:
		# fetch their portrait (a child of the SubViewport now)
		var p:= viewport.get_node_or_null(c.capitalize() + "Portrait") as CharacterPortrait
		if p == null:
			push_warning("Missing portrait node for " + c)
			continue
		
		if c == active_player: # if they are to be active
			# set their position and scale
			p.global_position = ACTIVE_POS
			p.scale = Vector3.ONE * ACTIVE_SCALE
			
			# assign them to the active character portrait in the rhythm core for controls
			core.character_portrait = p
		else: # if they are to be benched
			var bench_pos := BENCH_POS
			# calculate offset position
			bench_pos.y += bench_index * BENCH_SPACING_Y
			bench_pos.z += bench_index * BENCH_SPACING_Z
			# offset left and right every other benched char
			bench_pos.x += BENCH_OFFEST_X * (1 if bench_index%2 == 0 else -1)
			
			# apply position and scale
			p.global_position = bench_pos
			p.scale = Vector3.ONE * BENCH_SCALE
			
			bench_index += 1

# set enemy layout
func _apply_enemies()-> void:
	# clear up past enemies
	for e in _spawned_enemies:
		if is_instance_valid(e): # in case enemy died and was removed by another block
			if e.get_parent():
				e.get_parent().remove_child(e) # unlink from parent
			e.queue_free()
	_spawned_enemies.clear()
	_enemy_counts.clear()
	
	# grab viewport
	var viewport := _get_portrait_viewport()
	if viewport == null:
		push_warning("Missing enemy portrait SubViewport at: " + VIEWPORT_PATH)
		return
	
	# iterate through enemies needed to be loaded
	var count := active_enemies.size()
	for i in count:
		# create enemy object
		var enemy := _make_enemy(active_enemies[i])
		
		# set position
		enemy.position = ENEMY_POS
		#calculate enemy x offset
		enemy.position.x = ((2.0 * i)/(count - 1.0) -1) * ENEMY_SPACING_X
		# set scale
		enemy.scale = Vector3.ONE * ENEMY_SCALE
		
		# add to viewport
		viewport.add_child(enemy)
		# note that it has been added
		_spawned_enemies.append(enemy)

# create enemy object
func _make_enemy(enemy_name: String) -> EnemyPortrait:
	# make a new enemy object
	var enemy := EnemyPortrait.new()
	
	var index: int = _enemy_counts.get(enemy_name,0) # get associated count
	enemy.name = "%s_%d" % [enemy_name, index] # name in format [enemy]_[index] eg skeleton1_2
	_enemy_counts[enemy_name] = index + 1 # increment type count
	
	# set to load enemy model
	enemy.character_name = enemy_name
	return enemy
