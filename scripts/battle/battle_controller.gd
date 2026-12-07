class_name Battle
extends Node2D

const ENCOUNTER_ID: StringName = &"demo_boss"
const PLAYER_HEALTH: float = 100.0
const BOSS_HEALTH: float = 5500.0

@export_enum("Guitar:1", "Bass:2", "Keys:3", "Drums:4")
var player_instrument: int = ItemDefinition.Instrument.GUITAR

@export_group("Boss Rhythm Penalties")
@export var missed_note_penalty: RhythmPenalty
@export var extra_note_penalty: RhythmPenalty

@onready var _health_bar = $BattleHud/HealthBar
@onready var _rhythm_core: RhythmCore = $RhythmCore
@onready var _player_health_label: Label = $BattleHud/Readout/PlayerHealth
@onready var _boss_health_label: Label = $BattleHud/Readout/BossHealth
@onready var _result_label: Label = $BattleHud/Readout/Result
@onready var _retry_button: Button = $BattleHud/Readout/RetryButton

var _state: BattleState
var _resolver: BattleResolver = BattleResolver.new()
var _chart_finished: bool = false


func _ready() -> void:
	_state = BattleState.new(PLAYER_HEALTH, BOSS_HEALTH, GameState.get_battle_loadout())
	_rhythm_core.note_judged.connect(_on_rhythm_core_note_judged)
	_rhythm_core.extra_note_played.connect(_on_rhythm_core_extra_note_played)
	_rhythm_core.chart_completed.connect(_on_rhythm_core_chart_completed)
	_retry_button.pressed.connect(_on_retry_button_pressed)
	_rhythm_core.set_perfect_window_bonus(_state.get_modifier(
		ItemDefinition.Effect.PERFECT_WINDOW, ItemDefinition.Instrument.ALL
	))
	_refresh_health()


func _process(delta: float) -> void:
	_resolver.advance_effects(delta, _state)
	if _chart_finished:
		_resolver.finish_chart(_state)
	_publish_state()


func _on_rhythm_core_note_judged(event: RhythmJudgment) -> void:
	event.instrument = player_instrument as ItemDefinition.Instrument
	_resolver.resolve_judgment(event, _state, missed_note_penalty)
	_publish_state()


func _on_rhythm_core_extra_note_played(_lane: int, _song_time_sec: float) -> void:
	_resolver.resolve_rhythm_penalty(extra_note_penalty, _state)
	_publish_state()


func _on_rhythm_core_chart_completed() -> void:
	_chart_finished = true
	if _state.outcome == BattleState.Outcome.ACTIVE:
		_resolver.finish_chart(_state)
		_publish_state()


func _on_retry_button_pressed() -> void:
	var reload_result: Error = get_tree().reload_current_scene()
	if reload_result != OK:
		push_error("Could not restart the battle: %s" % error_string(reload_result))


func _publish_state() -> void:
	_refresh_health()
	if _state.outcome == BattleState.Outcome.ACTIVE or _retry_button.visible:
		return
	if _state.outcome == BattleState.Outcome.VICTORY:
		GameState.record_victory(ENCOUNTER_ID)
		_result_label.text = "Victory"
	else:
		_result_label.text = "Defeat"
	_retry_button.show()
	_rhythm_core.stop_chart()


func _refresh_health() -> void:
	_health_bar.health = _state.player_health
	_health_bar.update_health_ui()
	
	_health_bar.set_health(
	_state.player_health,
	_state.player_max_health
)
	_player_health_label.text = "Player HP: %.1f / %.0f" % [
		_state.player_health, _state.player_max_health,
	]
	_boss_health_label.text = "Boss HP: %.1f / %.0f" % [
		_state.boss_health, _state.boss_max_health,
	]
