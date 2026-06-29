extends CanvasLayer
class_name KillcamUI

## Killcam HUD — COD MW2019 style (player.py show_dead_message).
## Parent must be Player. Connects automatically in _ready.

const PULSE_DURATION := 0.2
const PULSE_SCALE := 1.1
const FLASHBACK_FADE := 0.3

@onready var _overlay: ColorRect = $Overlay
@onready var _flashback: ColorRect = $Flashback
@onready var _death_text: Label = $Center/VBox/DeathText
@onready var _countdown: Label = $Center/VBox/Countdown
@onready var _hint: Label = $Center/VBox/Hint

var _player: Player
var _pulse_timer := 0.0
var _base_countdown_scale := 1.0


func _ready() -> void:
	_player = get_parent() as Player
	if _player == null:
		push_error("KillcamUI must be a child of Player.")
		return

	_base_countdown_scale = _countdown.scale.x
	_hide_all()

	_player.died.connect(_on_died)
	_player.killcam_countdown.connect(_on_killcam_countdown)
	_player.killcam_flashback_started.connect(_on_flashback_started)
	_player.respawned.connect(_on_respawned)


func _process(delta: float) -> void:
	if _pulse_timer > 0.0:
		_pulse_timer -= delta
		var t := _pulse_timer / PULSE_DURATION
		var s := lerpf(_base_countdown_scale * PULSE_SCALE, _base_countdown_scale, 1.0 - t)
		_countdown.scale = Vector2(s, s)


func _on_died() -> void:
	_overlay.visible = true
	_death_text.visible = true
	_countdown.visible = true
	_hint.visible = true
	_flashback.visible = false
	_flashback.modulate.a = 0.0
	_countdown.text = "4"
	_pulse_timer = PULSE_DURATION


func _on_killcam_countdown(count: int) -> void:
	if count <= 0:
		return
	_countdown.text = str(count)
	_pulse_timer = PULSE_DURATION


func _on_flashback_started() -> void:
	_countdown.visible = false
	_death_text.visible = false
	_hint.visible = false

	_flashback.visible = true
	_flashback.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_flashback, "modulate:a", 1.0, FLASHBACK_FADE).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func _on_respawned() -> void:
	_hide_all()


func _hide_all() -> void:
	_overlay.visible = false
	_flashback.visible = false
	_flashback.modulate.a = 0.0
	_death_text.visible = false
	_countdown.visible = false
	_hint.visible = false
