extends CanvasLayer
class_name ScopeOverlay

## Sniper scope overlay — ported from player.py create_scope_overlay / create_zoom_indicator.
## Parent must be Player.

const ZOOM_LABELS: Array[int] = [10, 15, 20, 25, 30, 35, 40, 45, 50]
const SCOPE_FOV_MIN := 5.0
const SCOPE_FOV_MAX := 40.0

const RETICLE_COLOR := Color(1.0, 0.0, 0.0, 1.0)
const LINE_LENGTH := 48.0
const LINE_THICKNESS := 2.0
const GAP := 12.0
const DOT_SIZE := 6.0
const MIL_SPACING := 20.0
const MIL_SMALL := 8.0
const MIL_LARGE := 12.0

@onready var _vignette: ColorRect = $Vignette
@onready var _reticle_root: Control = $Reticle
@onready var _zoom_panel: Control = $ZoomPanel
@onready var _zoom_marker: ColorRect = $ZoomPanel/ZoomMarker
@onready var _zoom_labels: VBoxContainer = $ZoomPanel/ZoomLabels

var _player: Player
var _vignette_material: ShaderMaterial


func _ready() -> void:
	_player = get_parent() as Player
	if _player == null:
		push_error("ScopeOverlay must be a child of Player.")
		return

	_vignette_material = _vignette.material as ShaderMaterial
	call_deferred("_build_reticle")
	_build_zoom_labels()
	_hide_scope()

	_player.scoped_changed.connect(_on_scoped_changed)
	get_viewport().size_changed.connect(_update_aspect)


func _process(_delta: float) -> void:
	if visible and _vignette_material:
		_update_aspect()


func _update_aspect() -> void:
	if _vignette_material == null:
		return
	var vp := get_viewport().get_visible_rect().size
	if vp.y > 0.0:
		_vignette_material.set_shader_parameter("aspect_ratio", vp.x / vp.y)


func _on_scoped_changed(is_scoped: bool, fov: float) -> void:
	if is_scoped:
		_show_scope(fov)
	else:
		_hide_scope()


func _show_scope(fov: float) -> void:
	visible = true
	call_deferred("_update_zoom_marker", fov)


func _hide_scope() -> void:
	visible = false


func _update_zoom_marker(fov: float) -> void:
	var normalized := clampf((fov - SCOPE_FOV_MIN) / (SCOPE_FOV_MAX - SCOPE_FOV_MIN), 0.0, 1.0)
	var panel_h := _zoom_panel.size.y
	if panel_h <= 0.0:
		panel_h = 360.0
	var y_pos := lerpf(8.0, panel_h - 16.0, normalized)
	_zoom_marker.position.y = y_pos


func _build_reticle() -> void:
	for child in _reticle_root.get_children():
		child.queue_free()

	var center := _reticle_root.size * 0.5
	if center == Vector2.ZERO:
		center = get_viewport().get_visible_rect().size * 0.5

	# Horizontal lines
	_add_line(
		center + Vector2(-GAP - LINE_LENGTH, 0.0),
		Vector2(LINE_LENGTH, LINE_THICKNESS)
	)
	_add_line(
		center + Vector2(GAP, 0.0),
		Vector2(LINE_LENGTH, LINE_THICKNESS)
	)
	# Vertical lines
	_add_line(
		center + Vector2(0.0, -GAP - LINE_LENGTH),
		Vector2(LINE_THICKNESS, LINE_LENGTH)
	)
	_add_line(
		center + Vector2(0.0, GAP),
		Vector2(LINE_THICKNESS, LINE_LENGTH)
	)

	# Center dot
	var dot := ColorRect.new()
	dot.color = RETICLE_COLOR
	dot.custom_minimum_size = Vector2(DOT_SIZE, DOT_SIZE)
	dot.size = Vector2(DOT_SIZE, DOT_SIZE)
	dot.position = center - Vector2(DOT_SIZE, DOT_SIZE) * 0.5
	_reticle_root.add_child(dot)

	# Mil-dots (7 per axis, player.py)
	for i in range(1, 8):
		var dist := float(i) * MIL_SPACING
		var mil_len := MIL_LARGE if i % 5 == 0 else MIL_SMALL
		var thick := 1.0

		_add_line(center + Vector2(GAP + LINE_LENGTH + dist, -mil_len * 0.5), Vector2(thick, mil_len))
		_add_line(center + Vector2(-GAP - LINE_LENGTH - dist - thick, -mil_len * 0.5), Vector2(thick, mil_len))
		_add_line(center + Vector2(-mil_len * 0.5, GAP + LINE_LENGTH + dist), Vector2(mil_len, thick))
		_add_line(center + Vector2(-mil_len * 0.5, -GAP - LINE_LENGTH - dist - thick), Vector2(mil_len, thick))


func _add_line(pos: Vector2, size: Vector2) -> void:
	var line := ColorRect.new()
	line.color = RETICLE_COLOR
	line.custom_minimum_size = size
	line.size = size
	line.position = pos
	_reticle_root.add_child(line)


func _build_zoom_labels() -> void:
	for child in _zoom_labels.get_children():
		child.queue_free()

	for zoom in ZOOM_LABELS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var tick := ColorRect.new()
		tick.color = Color(1.0, 1.0, 1.0, 0.6)
		tick.custom_minimum_size = Vector2(16.0, 2.0)
		tick.size = Vector2(16.0, 2.0)
		row.add_child(tick)

		var label := Label.new()
		label.text = "%dx" % zoom
		label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.85))
		label.add_theme_font_size_override("font_size", 14)
		row.add_child(label)

		_zoom_labels.add_child(row)
