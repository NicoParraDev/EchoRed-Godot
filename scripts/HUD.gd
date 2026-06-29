extends CanvasLayer
class_name HUD

## EchoRed HUD — migrado de hud.py, hitmarker.py, damage_indicator.py, realistic_blood.py

const ACTIONS_PATH := "res://assets/hud/actions/"
const WEAPONS_PATH := "res://assets/weapons_icons/"
const BLOOD_PATH := "res://assets/hud/blood/"
const DAMAGE_TEX := "res://assets/hud/damage/damage_indicator.png"

const HIT_COLORS := {
	"head": Color(1.0, 0.92, 0.2),
	"torso": Color.WHITE,
	"leg": Color(1.0, 0.55, 0.1),
	"kill": Color(1.0, 0.15, 0.15),
}

const DIRECTION_MARGINS := {
	"north": Vector2(0.0, -0.38),
	"northeast": Vector2(0.28, -0.28),
	"east": Vector2(0.38, 0.0),
	"southeast": Vector2(0.28, 0.28),
	"south": Vector2(0.0, 0.38),
	"southwest": Vector2(-0.28, 0.28),
	"west": Vector2(-0.38, 0.0),
	"northwest": Vector2(-0.28, -0.28),
}

const DIRECTION_ROTATIONS := {
	"north": 0.0,
	"northeast": 45.0,
	"east": 90.0,
	"southeast": 135.0,
	"south": 180.0,
	"southwest": 225.0,
	"west": 270.0,
	"northwest": 315.0,
}

# --- Nodos principales ---
@onready var _crosshair_h: ColorRect = $Crosshair/HLine
@onready var _crosshair_v: ColorRect = $Crosshair/VLine
@onready var _health_icon: TextureRect = $HealthPanel/HealthIcon
@onready var _health_border: ColorRect = $HealthPanel/HealthBorder
@onready var _health_bar: ColorRect = $HealthPanel/HealthBar
@onready var _health_damage: ColorRect = $HealthPanel/HealthDamageOverlay
@onready var _health_text: Label = $HealthPanel/HealthText
@onready var _ammo_text: Label = $AmmoPanel/AmmoText
@onready var _max_ammo_text: Label = $AmmoPanel/MaxAmmoText
@onready var _weapon_name: Label = $AmmoPanel/WeaponName
@onready var _reload_text: Label = $ReloadText
@onready var _stance_icon: TextureRect = $StatusPanel/StanceIcon
@onready var _movement_icon: TextureRect = $StatusPanel/MovementIcon
@onready var _enemies_text: Label = $EnemiesPanel/EnemiesText
@onready var _hitmarker: Control = $Hitmarker
@onready var _hit_top: ColorRect = $Hitmarker/Top
@onready var _hit_bottom: ColorRect = $Hitmarker/Bottom
@onready var _hit_left: ColorRect = $Hitmarker/Left
@onready var _hit_right: ColorRect = $Hitmarker/Right
@onready var _blood_layer: Control = $BloodLayer
@onready var _damage_layer: Control = $DamageLayer

var _player: Player
var _texture_cache: Dictionary = {}
var _last_health: float = 100.0
var _damage_overlay_health: float = 100.0
var _damage_anim_timer: float = 0.0
const DAMAGE_ANIM_DURATION := 0.5
const HEALTH_BAR_WIDTH := 250.0

# Hitmarker
var _hit_visible := false
var _hit_timer := 0.0
var _hit_duration := 0.15
var _hit_cooldown := 0.0
const HIT_COOLDOWN := 0.1

# Blood (realistic_blood.py)
var _blood_cooldown := 0.0
const BLOOD_COOLDOWN := 0.35
var _active_blood_nodes: Array[Node] = []

# Damage indicator
var _damage_indicator_tex: Texture2D
var _active_damage_indicator: Control


func _ready() -> void:
	_player = get_parent() as Player
	if _player == null:
		push_error("HUD must be a child of Player.")
		return

	_last_health = _player.health
	_damage_indicator_tex = _load_tex(DAMAGE_TEX)
	_hide_hitmarker()

	_health_border.custom_minimum_size = Vector2(HEALTH_BAR_WIDTH, 12)
	_health_bar.custom_minimum_size = Vector2(HEALTH_BAR_WIDTH, 12)
	_health_damage.custom_minimum_size = Vector2(HEALTH_BAR_WIDTH, 12)

	_player.damage_taken.connect(_on_damage_taken)
	_player.stance_changed.connect(_on_stance_changed)
	_player.scoped_changed.connect(_on_scoped_changed)
	_player.died.connect(_on_player_died)
	_player.respawned.connect(_on_player_respawned)

	_update_weapon_icon()
	_on_stance_changed(_player.get_stance())


func _process(delta: float) -> void:
	if _player == null or _player.dead:
		visible = false
		return
	visible = true

	_update_health(delta)
	_update_ammo()
	_update_status_icons()
	_update_enemies()
	_update_crosshair()
	_update_hitmarker(delta)

	if _blood_cooldown > 0.0:
		_blood_cooldown -= delta
	if _hit_cooldown > 0.0:
		_hit_cooldown -= delta


# --- Salud (hud.py) ---

func _update_health(delta: float) -> void:
	_health_text.text = str(int(_player.health))
	var pct := clampf(_player.health / _player.max_health, 0.0, 1.0)
	var full_w: float = HEALTH_BAR_WIDTH
	var bar_w := full_w * pct
	_health_bar.size.x = bar_w
	_health_border.size.x = bar_w

	var colors := _health_colors(pct)
	_health_bar.color = colors.bar
	_health_border.color = colors.border

	if _player.health < _last_health:
		_damage_anim_timer = DAMAGE_ANIM_DURATION
		_damage_overlay_health = _last_health
		_pulse_health()
	_last_health = _player.health

	if _damage_anim_timer > 0.0:
		_damage_anim_timer -= delta
		_health_damage.visible = true
		var dmg_pct := clampf(_damage_overlay_health / _player.max_health, 0.0, 1.0)
		_health_damage.size.x = full_w * dmg_pct
		var blink := 0.6 if int(Time.get_ticks_msec() / 100.0) % 2 == 0 else 0.3
		_health_damage.color = Color(1.0, 0.0, 0.0, blink)
	else:
		_health_damage.visible = false


func _health_colors(pct: float) -> Dictionary:
	if pct > 0.85:
		return {"bar": Color.GREEN, "border": Color(0.0, 1.0, 0.0, 0.78)}
	elif pct > 0.5:
		var t := (0.85 - pct) / 0.35
		return {
			"bar": Color(t, 1.0, 0.0),
			"border": Color(t, 1.0, 0.0, 0.78),
		}
	elif pct > 0.2:
		var t := (0.5 - pct) / 0.3
		return {
			"bar": Color(1.0, 1.0 - t, 0.0),
			"border": Color(1.0, 1.0 - t, 0.0, 0.78),
		}
	var flash := Color.RED if int(Time.get_ticks_msec() / 250.0) % 2 == 0 else Color(1.0, 0.3, 0.3)
	return {"bar": flash, "border": Color(1.0, 0.0, 0.0, 0.78)}


func _pulse_health() -> void:
	var tween := create_tween()
	tween.tween_property(_health_icon, "scale", Vector2(1.15, 1.15), 0.12)
	tween.tween_property(_health_icon, "scale", Vector2.ONE, 0.18)
	var tween2 := create_tween()
	tween2.tween_property(_health_text, "scale", Vector2(1.2, 1.2), 0.12)
	tween2.tween_property(_health_text, "scale", Vector2.ONE, 0.18)


# --- Munición / postura (hud.py) ---

func _update_ammo() -> void:
	_ammo_text.text = str(_player.weapon_ammo)
	_max_ammo_text.text = str(_player.weapon_mag_size)
	_weapon_name.text = _player.current_weapon_name.to_upper()

	if _player.weapon_ammo == 0:
		_ammo_text.add_theme_color_override("font_color", Color.RED)
	elif _player.weapon_ammo <= int(_player.weapon_mag_size * 0.25):
		var blink := Color.RED if int(Time.get_ticks_msec() / 333.0) % 2 == 0 else Color.WHITE
		_ammo_text.add_theme_color_override("font_color", blink)
	else:
		_ammo_text.add_theme_color_override("font_color", Color.WHITE)

	if _player.weapon_reloading:
		_reload_text.text = "¡RECARGANDO!"
		_reload_text.visible = true
	elif _player.weapon_ammo == 0 or _player.weapon_ammo <= int(_player.weapon_mag_size * 0.25):
		_reload_text.text = "¡RECARGA!"
		_reload_text.visible = true
	else:
		_reload_text.visible = false


func _update_status_icons() -> void:
	var stance := _player.get_stance()
	match stance:
		Player.Stance.STANDING:
			_set_icon(_stance_icon, ACTIONS_PATH + "standing.png", Color(0.4, 0.78, 1.0))
		Player.Stance.CROUCHED:
			_set_icon(_stance_icon, ACTIONS_PATH + "crouched.png", Color(1.0, 0.78, 0.4))
		Player.Stance.PRONE:
			_set_icon(_stance_icon, ACTIONS_PATH + "prone.png", Color(1.0, 0.4, 0.4))

	if _player.is_tactical_sprinting:
		_set_icon(_movement_icon, ACTIONS_PATH + "tactical_sprint.png", Color(1.0, 0.55, 0.0))
	elif _player.sprinting:
		_set_icon(_movement_icon, ACTIONS_PATH + "sprinting.png", Color(0.4, 0.78, 1.0))
	elif _player.is_tactical_crouching:
		_set_icon(_movement_icon, ACTIONS_PATH + "crouched.png", Color(1.0, 0.7, 0.0))
	else:
		_set_icon(_movement_icon, ACTIONS_PATH + "walking.png", Color(0.78, 0.78, 0.78, 0.7))


func _on_stance_changed(_stance: Player.Stance) -> void:
	_update_status_icons()
	_update_weapon_icon()


func _update_weapon_icon() -> void:
	var path := _weapon_icon_path(_player.current_weapon_name)
	if path.is_empty():
		return
	var tex := _load_tex(path)
	if tex and has_node("AmmoPanel/WeaponIcon"):
		var icon: TextureRect = $AmmoPanel/WeaponIcon
		icon.texture = tex


func _update_enemies() -> void:
	var count := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyPlaceholder and (node as EnemyPlaceholder).alive:
			count += 1
		elif node.has_method("get") and node.get("alive") == true:
			count += 1
	_enemies_text.text = str(count)


func _update_crosshair() -> void:
	var scoped := _player.aiming and _player.current_weapon_name.to_lower() in Player.SNIPER_WEAPONS
	_crosshair_h.visible = not scoped
	_crosshair_v.visible = not scoped
	var alpha := 0.4 if scoped else 0.78
	_crosshair_h.color = Color(1.0, 1.0, 1.0, alpha)
	_crosshair_v.color = Color(1.0, 1.0, 1.0, alpha)


func _on_scoped_changed(_is_scoped: bool, _fov: float) -> void:
	_update_crosshair()


# --- Hitmarker (hitmarker.py) ---

func show_hit(hit_type: String = "torso", _damage: float = 0.0) -> void:
	if _player.dead or _hit_cooldown > 0.0:
		return
	_hit_cooldown = HIT_COOLDOWN
	var col: Color = HIT_COLORS.get(hit_type, Color.WHITE)
	match hit_type:
		"head":
			_hit_duration = 0.2
		"leg":
			_hit_duration = 0.12
		"kill":
			_hit_duration = 0.25
		_:
			_hit_duration = 0.15

	for line in [_hit_top, _hit_bottom, _hit_left, _hit_right]:
		line.color = col

	_hit_visible = true
	_hit_timer = 0.0
	_hitmarker.visible = true
	_hitmarker.scale = Vector2(0.5, 0.5)
	_hitmarker.modulate.a = 1.0
	_camera_shake(hit_type == "head")


func _update_hitmarker(delta: float) -> void:
	if not _hit_visible:
		return
	_hit_timer += delta
	if _hit_timer >= _hit_duration:
		_hide_hitmarker()
		return

	var t := _hit_timer / _hit_duration
	if t < 0.3:
		_hitmarker.scale = Vector2.ONE.lerp(Vector2(1.3, 1.3), t / 0.3)
	elif t < 0.7:
		_hitmarker.scale = Vector2(1.3, 1.3)
	else:
		var ft := (t - 0.7) / 0.3
		_hitmarker.scale = Vector2(1.3, 1.3).lerp(Vector2.ONE, ft)
		_hitmarker.modulate.a = 1.0 - ft


func _hide_hitmarker() -> void:
	_hit_visible = false
	_hitmarker.visible = false
	_hitmarker.scale = Vector2.ONE
	_hitmarker.modulate.a = 1.0


func _camera_shake(strong: bool) -> void:
	var cam: Camera3D = _player.get_node_or_null("Head/Camera3D")
	if cam == null:
		return
	var intensity := 0.008 if strong else 0.005
	var orig := cam.position
	var tween := create_tween()
	tween.tween_property(cam, "position", orig + Vector3(randf_range(-intensity, intensity), randf_range(-intensity, intensity), 0.0), 0.02)
	tween.tween_property(cam, "position", orig + Vector3(randf_range(-intensity, intensity), randf_range(-intensity, intensity), 0.0), 0.02)
	tween.tween_property(cam, "position", orig, 0.04)


# --- Damage indicator (damage_indicator.py) ---

func show_damage_indicator(attacker_position: Vector3, damage_amount: float = 10.0) -> void:
	if _player.dead:
		return
	_clear_damage_indicator()

	var direction := _calc_direction(attacker_position)
	var intensity := clampf(damage_amount / 30.0, 0.3, 1.0)

	var indicator := TextureRect.new()
	indicator.texture = _damage_indicator_tex
	indicator.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	indicator.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	indicator.custom_minimum_size = Vector2(80, 80)
	indicator.size = Vector2(80, 80)
	indicator.modulate = Color(1.0, 1.0, 1.0, 0.0)
	indicator.pivot_offset = Vector2(40, 40)
	indicator.rotation_degrees = DIRECTION_ROTATIONS.get(direction, 0.0)

	var vp := get_viewport().get_visible_rect().size
	var margin: Vector2 = DIRECTION_MARGINS.get(direction, Vector2.ZERO)
	indicator.position = Vector2(vp.x * 0.5, vp.y * 0.5) + Vector2(margin.x * vp.x, margin.y * vp.y) - Vector2(40, 40)

	_damage_layer.add_child(indicator)
	_active_damage_indicator = indicator

	var tween := create_tween()
	indicator.scale = Vector2(0.1, 0.1)
	tween.parallel().tween_property(indicator, "scale", Vector2(0.65, 0.65), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(indicator, "modulate:a", intensity, 0.2)
	tween.chain().tween_property(indicator, "modulate:a", 0.0, 0.7).set_delay(0.5)
	tween.chain().tween_callback(_clear_damage_indicator)


func _calc_direction(attacker_position: Vector3) -> String:
	var cam: Camera3D = _player.get_node("Head/Camera3D")
	var forward := -cam.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var to_attacker := attacker_position - cam.global_position
	to_attacker.y = 0.0
	if to_attacker.length() < 0.01:
		return "north"
	to_attacker = to_attacker.normalized()
	var cross := forward.x * to_attacker.z - forward.z * to_attacker.x
	var dot := forward.dot(to_attacker)
	var angle := fmod(rad_to_deg(atan2(cross, dot)) + 360.0, 360.0)

	if angle >= 337.5 or angle < 22.5:
		return "north"
	elif angle < 67.5:
		return "northeast"
	elif angle < 112.5:
		return "east"
	elif angle < 157.5:
		return "southeast"
	elif angle < 202.5:
		return "south"
	elif angle < 247.5:
		return "southwest"
	elif angle < 292.5:
		return "west"
	return "northwest"


func _clear_damage_indicator() -> void:
	if _active_damage_indicator and is_instance_valid(_active_damage_indicator):
		_active_damage_indicator.queue_free()
	_active_damage_indicator = null


# --- Sangre realista (realistic_blood.py) ---

func show_blood_effect(phase: int = 1, duration: float = 2.0) -> void:
	if _player.dead or _blood_cooldown > 0.0:
		return
	_blood_cooldown = BLOOD_COOLDOWN
	_clear_blood()

	match phase:
		1:
			_spawn_blood_drops(2, 4, "small", 0.18, duration, 1)
		2:
			_spawn_blood_drops(4, 7, "medium", 0.22, duration, 2, true)
		3:
			_spawn_blood_drops(6, 10, "large", 0.28, duration, 3, true, true)
		_:
			_spawn_blood_drops(2, 4, "small", 0.18, duration, 1)


func _spawn_blood_drops(min_c: int, max_c: int, size_key: String, alpha: float, duration: float, phase: int, splashes: bool = false, smears: bool = false) -> void:
	var count := randi_range(min_c, max_c)
	var vp := get_viewport().get_visible_rect().size
	var peak: float = {1: 0.42, 2: 0.52, 3: 0.62}.get(phase, 0.5)

	for i in count:
		var tex_path := "%sblood_drop_%s_%d.png" % [BLOOD_PATH, size_key, randi_range(1, 5 if size_key != "large" else 4)]
		var drop := _make_blood_sprite(tex_path, alpha, vp)
		_blood_layer.add_child(drop)
		_active_blood_nodes.append(drop)

		var tween := create_tween()
		drop.modulate.a = 0.0
		tween.tween_property(drop, "modulate:a", peak, 0.28)
		tween.tween_property(drop, "modulate:a", 0.0, 1.2).set_delay(maxf(0.0, duration - 1.2))

		if splashes and randf() < (0.35 if smears else 0.18):
			var splash_path := "%sblood_splash_%d.png" % [BLOOD_PATH, randi_range(1, 2)]
			var splash := _make_blood_sprite(splash_path, alpha * 0.55, vp, drop.position + Vector2(randf_range(-20, 20), randf_range(-20, 20)))
			_blood_layer.add_child(splash)
			_active_blood_nodes.append(splash)

		if smears and randf() < 0.22:
			var smear_path := "%sblood_smear_%d.png" % [BLOOD_PATH, randi_range(1, 3)]
			var smear := _make_blood_sprite(smear_path, alpha * 0.75, vp, drop.position + Vector2(randf_range(-30, 30), randf_range(-30, 30)))
			_blood_layer.add_child(smear)
			_active_blood_nodes.append(smear)

	get_tree().create_timer(duration + 1.3).timeout.connect(_clear_blood)


func _make_blood_sprite(path: String, alpha: float, vp: Vector2, pos: Vector2 = Vector2.ZERO) -> TextureRect:
	var node := TextureRect.new()
	node.texture = _load_tex(path)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var size := randf_range(48.0, 120.0)
	node.custom_minimum_size = Vector2(size, size)
	node.size = Vector2(size, size)
	if pos == Vector2.ZERO:
		pos = Vector2(
			randf_range(vp.x * 0.15, vp.x * 0.85),
			randf_range(vp.y * 0.15, vp.y * 0.85)
		)
	node.position = pos - Vector2(size, size) * 0.5
	node.modulate = Color(0.7, 0.0, 0.0, alpha)
	return node


func _clear_blood() -> void:
	for node in _active_blood_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_active_blood_nodes.clear()


# --- Eventos del jugador ---

func _on_damage_taken(amount: float, attacker_position: Vector3) -> void:
	var phase := 1
	var duration := 1.5
	if amount <= 15.0:
		phase = 1
		duration = 1.5
	elif amount <= 30.0:
		phase = 2
		duration = 2.5
	else:
		phase = 3
		duration = 3.5

	show_blood_effect(phase, duration)
	if attacker_position != Vector3.ZERO:
		show_damage_indicator(attacker_position, amount)


func _on_player_died() -> void:
	visible = false
	_clear_blood()
	_clear_damage_indicator()
	_hide_hitmarker()


func _on_player_respawned() -> void:
	visible = true
	_last_health = _player.health


# --- Utilidades ---

func _load_tex(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_texture_cache[path] = tex
	return tex


func _set_icon(rect: TextureRect, path: String, tint: Color) -> void:
	var tex := _load_tex(path)
	if tex:
		rect.texture = tex
	rect.modulate = tint


func _weapon_icon_path(weapon_name: String) -> String:
	var weapon_lower := weapon_name.to_lower()
	var weapon_map := {
		"ak-47": "ak47_icon.png",
		"m4a1": "m4a1_icon.png",
		"glock 17": "glock17_icon.png",
		"colt 1911": "colt1911_icon.png",
		"uzi": "uzi_icon.png",
		"mp5": "mp5_icon.png",
		"mosin-nagant": "mosin_nagant_icon.png",
		"barrett m82": "barrett_m82_icon.png",
		"remington 870": "remington870_icon.png",
		"spas-12": "spas12_icon.png",
		"m60": "m60_icon.png",
		"pkm": "pkm_icon.png",
		"colt python": "colt_python_icon.png",
		"s&w 500": "sw500_icon.png",
		"rpg-7": "rpg7_icon.png",
		"at4": "at4_icon.png",
		"ballesta": "ballesta_icon.png",
		"crossbow": "ballesta_icon.png",
		"granada": "granade_icon.png",
		"cuchillo": "knife_icon.png",
		"knife": "knife_icon.png",
		"hacha": "axe_icon.png",
		"axe": "axe_icon.png",
	}
	for key in weapon_map:
		if key in weapon_lower:
			return WEAPONS_PATH + weapon_map[key]
	return ""
