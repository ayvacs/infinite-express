@tool
extends Node2D

const BANNER_WIDTH: float = 1440.0
const BANNER_HEIGHT: float = 480.0
const TRACK_Y: float = 405.0
const TIE_SPACING: float = 40.0

var _mountain_sprites: Array[Sprite2D] = []
var _mountain_width: float = 0.0
var _ties: Array[Polygon2D] = []
var _streaks: Array[Polygon2D] = []
var _world_speed_mult: float = 1.0

@onready var mountain_bg: StaticBody2D = $MountainBG
@onready var rooms_container: Node2D = $RoomsContainer
@onready var shader_rect: ColorRect = $ShaderContainer/ColorRect


func _ready() -> void:
	if not Engine.is_editor_hint():
		# Resize window to 3:1 GitHub banner aspect ratio when run from the Godot editor
		var win := get_window()
		if win != null:
			win.size = Vector2i(int(BANNER_WIDTH), int(BANNER_HEIGHT))
			win.content_scale_size = Vector2i(int(BANNER_WIDTH), int(BANNER_HEIGHT))
		if is_instance_valid(shader_rect):
			shader_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_setup_mountain_parallax()
	_setup_rail_track()
	_setup_speed_streaks()
	_configure_banner_cars()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_update_mountain_parallax(delta)
	_update_rail_track(delta)
	_update_speed_streaks(delta)


func _configure_banner_cars() -> void:
	var car_2 := rooms_container.get_node_or_null("Car2") as TrainRoom
	if car_2 != null:
		car_2.set_player_visible(false)


func _setup_mountain_parallax() -> void:
	var base := mountain_bg.get_node("Sprite2D") as Sprite2D
	if base == null or base.texture == null:
		return
	_mountain_width = base.texture.get_width() * base.scale.x
	_mountain_sprites.append(base)
	for i in range(1, 3):
		var copy := base.duplicate() as Sprite2D
		copy.flip_h = (i % 2 == 1)
		copy.position.x = base.position.x - _mountain_width * float(i)
		mountain_bg.add_child(copy)
		_mountain_sprites.append(copy)


func _update_mountain_parallax(delta: float) -> void:
	if _mountain_sprites.is_empty():
		return
	var shift := 28.0 * _world_speed_mult * delta
	var min_x := INF
	for spr in _mountain_sprites:
		spr.position.x += shift
		min_x = minf(min_x, spr.position.x)
	for spr in _mountain_sprites:
		if spr.position.x - _mountain_width * 0.5 > BANNER_WIDTH + 600.0:
			spr.position.x = min_x - _mountain_width
			min_x = spr.position.x


func _setup_rail_track() -> void:
	var track := Node2D.new()
	track.name = "RailTrack"
	track.z_index = 2

	var rail := Polygon2D.new()
	rail.polygon = PackedVector2Array([
		Vector2(0, TRACK_Y),
		Vector2(BANNER_WIDTH, TRACK_Y),
		Vector2(BANNER_WIDTH, TRACK_Y + 4),
		Vector2(0, TRACK_Y + 4),
	])
	rail.color = Color(0.12, 0.12, 0.12, 1.0)
	track.add_child(rail)

	var count := int(ceil((BANNER_WIDTH + 40.0) / TIE_SPACING)) + 1
	for i in range(count):
		var tie := Polygon2D.new()
		tie.polygon = PackedVector2Array([
			Vector2(-6, TRACK_Y + 4),
			Vector2(6, TRACK_Y + 4),
			Vector2(8, TRACK_Y + 11),
			Vector2(-8, TRACK_Y + 11),
		])
		tie.position.x = -20.0 + float(i) * TIE_SPACING
		tie.color = Color(0.22, 0.22, 0.22, 1.0)
		track.add_child(tie)
		_ties.append(tie)

	add_child(track)


func _update_rail_track(delta: float) -> void:
	var shift := 280.0 * _world_speed_mult * delta
	var wrap_span := float(_ties.size()) * TIE_SPACING
	for tie in _ties:
		tie.position.x += shift
		if tie.position.x > BANNER_WIDTH + 20.0:
			tie.position.x -= wrap_span


func _setup_speed_streaks() -> void:
	var streaks := Node2D.new()
	streaks.name = "SpeedStreaks"
	streaks.z_index = 1

	var configs := [
		Vector3(120.0, 90.0, 75.0),
		Vector3(460.0, 72.0, 100.0),
		Vector3(880.0, 435.0, 90.0),
		Vector3(1240.0, 452.0, 65.0),
		Vector3(310.0, 444.0, 60.0),
	]
	for cfg in configs:
		var streak := Polygon2D.new()
		streak.polygon = PackedVector2Array([
			Vector2(0, 0),
			Vector2(cfg.z, 0),
			Vector2(cfg.z, 2),
			Vector2(0, 2),
		])
		streak.position = Vector2(cfg.x, cfg.y)
		streak.color = Color(0.75, 0.75, 0.75, 0.45)
		streaks.add_child(streak)
		_streaks.append(streak)

	add_child(streaks)


func _update_speed_streaks(delta: float) -> void:
	var shift := 420.0 * _world_speed_mult * delta
	for streak in _streaks:
		streak.position.x += shift
		if streak.position.x > BANNER_WIDTH + 40.0:
			streak.position.x = -120.0
