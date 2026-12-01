extends Node2D

const TRAIN_ROOM_SCENE: PackedScene = preload("res://scenes/train_room.tscn")
const SYNE_FONT: FontFile = preload("res://assets/SyneMono-Regular.ttf")
const ROOM_CENTER := Vector2(320.0, 275.0)
const TRACK_Y: float = 405.0
const TIE_SPACING: float = 40.0
const KEY_MAP: Dictionary = {
	KEY_W: "W",
	KEY_A: "A",
	KEY_S: "S",
	KEY_D: "D",
	KEY_I: "I",
	KEY_J: "J",
	KEY_K: "K",
	KEY_L: "L",
}

var current_room_number: int = 0
var _prev_room: TrainRoom = null
var _current_room: TrainRoom = null
var _next_room: TrainRoom = null
var _is_transitioning: bool = false
var _game_started: bool = false
var _is_dead: bool = false
var _world_speed_mult: float = 1.0

var _mountain_a: Sprite2D
var _mountain_b: Sprite2D
var _mountain_width: float = 0.0
var _ties: Array[Polygon2D] = []
var _streaks: Array[Polygon2D] = []

@onready var menu_container: CanvasLayer = $MenuContainer
@onready var game_name: Control = $MenuContainer/GameName
@onready var start_button: Button = $MenuContainer/Start
@onready var leave_button: Button = $MenuContainer/Leave
@onready var train_butt: StaticBody2D = $TrainButt
@onready var train_sprite: Sprite2D = $TrainButt/Train1
@onready var mountain_bg: StaticBody2D = $MountainBG
@onready var rooms_container: Node2D = $RoomsContainer
@onready var game_hud: CanvasLayer = $GameHUD
@onready var room_label: Label = $GameHUD/RoomLabel
@onready var next_room_button: Button = $GameHUD/NextRoomButton
@onready var audio_player: AudioStreamPlayer = $AudioStreamPlayer


func _ready() -> void:
	game_hud.visible = false
	next_room_button.disabled = true
	next_room_button.pivot_offset = next_room_button.size * 0.5
	room_label.pivot_offset = room_label.size * 0.5

	_setup_mountain_parallax()
	_setup_rail_track()
	_setup_speed_streaks()


func _process(delta: float) -> void:
	_update_mountain_parallax(delta)
	_update_rail_track(delta)
	_update_speed_streaks(delta)


func _unhandled_key_input(event: InputEvent) -> void:
	if _is_transitioning or _is_dead or _current_room == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if KEY_MAP.has(key_event.keycode):
			_current_room.handle_key_press(KEY_MAP[key_event.keycode])
			get_viewport().set_input_as_handled()


func start_game() -> void:
	if _game_started:
		return
	_game_started = true
	_is_transitioning = true
	SFX.play_click()
	SFX.play_whistle()

	start_button.disabled = true
	leave_button.disabled = true

	# find the exact right edge of the locomotive so room 1 couples seamlessly behind it
	var train_half_w := train_sprite.texture.get_width() * train_sprite.scale.x * 0.5
	var train_right_edge := train_butt.position.x + train_sprite.position.x + train_half_w
	var prev_car_right_target := ROOM_CENTER.x - TrainRoom.ROOM_SPACING + TrainRoom.ROOM_WIDTH * 0.5
	var delta_x := prev_car_right_target - train_right_edge

	# spawn room 1 (center target) and room 2 (right preview target) behind
	current_room_number = 1
	_current_room = _spawn_room(1, ROOM_CENTER.x - delta_x)
	_next_room = _spawn_room(2, ROOM_CENTER.x + TrainRoom.ROOM_SPACING - delta_x)
	_next_room.set_player_visible(false)

	# Surge world speed as the train pulls into view
	_surge_world_speed(2.4, 1.5)

	# fade menu out while the locomotive pulls Room 1 & 2 into view
	var tween := create_tween().set_parallel(true)
	tween.tween_property(game_name, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	tween.tween_property(start_button, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	tween.tween_property(leave_button, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)

	tween.tween_property(train_butt, "position:x", train_butt.position.x + delta_x, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_current_room, "position:x", ROOM_CENTER.x, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_next_room, "position:x", ROOM_CENTER.x + TrainRoom.ROOM_SPACING, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	await tween.finished

	menu_container.visible = false
	_current_room.play_enter_anim()

	room_label.text = "ROOM %d" % current_room_number
	game_hud.visible = true
	next_room_button.disabled = false

	# minimal slide-in for HUD without alpha-blending transparency artifacts
	var target_btn_y := next_room_button.position.y
	next_room_button.position.y = target_btn_y + 70.0
	var hud_tween := create_tween()
	hud_tween.tween_property(next_room_button, "position:y", target_btn_y, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await hud_tween.finished

	_is_transitioning = false
	_connect_room_signals(_current_room)
	_current_room.start_combat()


func next_room() -> void:
	if _is_transitioning or _is_dead or _current_room == null:
		return
	_is_transitioning = true
	next_room_button.disabled = true
	_current_room.stop_combat()

	var departing_prev := _prev_room
	var old_current := _current_room
	var old_next := _next_room

	# Player runs across the current room into the doorway of the next room
	await old_current.play_run_out()
	old_current.set_player_visible(false)

	current_room_number += 1
	var new_next := _spawn_room(current_room_number + 1, ROOM_CENTER.x + TrainRoom.ROOM_SPACING * 2.0)
	new_next.set_player_visible(false)

	# Hand off the running player seamlessly into the next room as the cars slide left
	old_next.play_run_in()
	_surge_world_speed(2.0, 0.65)
	SFX.play_whoosh()

	var tween := create_tween().set_parallel(true)
	if is_instance_valid(departing_prev):
		tween.tween_property(departing_prev, "position:x", departing_prev.position.x - TrainRoom.ROOM_SPACING, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	elif is_instance_valid(train_butt) and train_butt.visible:
		tween.tween_property(train_butt, "position:x", train_butt.position.x - TrainRoom.ROOM_SPACING, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(old_current, "position:x", ROOM_CENTER.x - TrainRoom.ROOM_SPACING, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(old_next, "position:x", ROOM_CENTER.x, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(new_next, "position:x", ROOM_CENTER.x + TrainRoom.ROOM_SPACING, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	await tween.finished

	if is_instance_valid(departing_prev):
		departing_prev.queue_free()
	elif is_instance_valid(train_butt) and train_butt.visible:
		train_butt.visible = false

	_prev_room = old_current
	_current_room = old_next
	_next_room = new_next

	_current_room.play_enter_anim()
	_punch_room_label()

	next_room_button.disabled = false
	_is_transitioning = false
	_connect_room_signals(_current_room)
	_current_room.start_combat()


func _connect_room_signals(room: TrainRoom) -> void:
	if not room.all_enemies_defeated.is_connected(_on_room_cleared):
		room.all_enemies_defeated.connect(_on_room_cleared)
	if not room.player_hit.is_connected(_on_player_died):
		room.player_hit.connect(_on_player_died)


func _on_room_cleared() -> void:
	if not _is_dead:
		next_room()


func _on_player_died() -> void:
	if _is_dead:
		return
	_is_dead = true
	_is_transitioning = true
	next_room_button.disabled = true
	SFX.play_death()

	# Screen shake on impact & decelerate the train
	var base_rooms_pos := rooms_container.position
	var shake_tween := create_tween()
	for step in [Vector2(-7, 4), Vector2(6, -5), Vector2(-4, 3), Vector2(3, -2), Vector2.ZERO]:
		shake_tween.tween_property(rooms_container, "position", base_rooms_pos + step, 0.045)

	var speed_tween := create_tween()
	speed_tween.tween_property(self, "_world_speed_mult", 0.08, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Hide corner HUD cleanly
	var hud_fade := create_tween().set_parallel(true)
	hud_fade.tween_property(room_label, "modulate:a", 0.0, 0.2)
	hud_fade.tween_property(next_room_button, "modulate:a", 0.0, 0.2)

	# Full-screen death overlay
	var overlay := CanvasLayer.new()
	overlay.layer = 20
	add_child(overlay)

	var curtain := ColorRect.new()
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.color = Color(0.0, 0.0, 0.0, 0.0)
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(curtain)

	var title := Label.new()
	title.text = "YOU DIED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 175)
	title.size = Vector2(640, 72)
	title.pivot_offset = title.size * 0.5
	title.scale = Vector2(1.35, 1.35)
	title.modulate.a = 0.0
	title.add_theme_font_override("font", SYNE_FONT)
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95, 1.0))
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	title.add_theme_constant_override("outline_size", 16)
	overlay.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "REACHED ROOM %d" % current_room_number
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle.position = Vector2(0, 245)
	subtitle.size = Vector2(640, 32)
	subtitle.modulate.a = 0.0
	subtitle.add_theme_font_override("font", SYNE_FONT)
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 1.0))
	subtitle.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	subtitle.add_theme_constant_override("outline_size", 8)
	overlay.add_child(subtitle)

	var intro_tween := create_tween().set_parallel(true)
	intro_tween.tween_property(curtain, "color:a", 0.78, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro_tween.tween_property(title, "modulate:a", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	intro_tween.tween_property(title, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro_tween.tween_property(subtitle, "modulate:a", 1.0, 0.4).set_delay(0.15)
	await intro_tween.finished

	await get_tree().create_timer(0.75).timeout

	var outro_tween := create_tween().set_parallel(true)
	outro_tween.tween_property(curtain, "color:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	outro_tween.tween_property(title, "modulate:a", 0.0, 0.35)
	outro_tween.tween_property(subtitle, "modulate:a", 0.0, 0.35)
	if is_instance_valid(audio_player):
		outro_tween.tween_property(audio_player, "volume_db", -30.0, 0.45)
	await outro_tween.finished

	get_tree().reload_current_scene()


func _surge_world_speed(peak: float, duration: float) -> void:
	var tween := create_tween()
	tween.tween_property(self, "_world_speed_mult", peak, duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_world_speed_mult", 1.0, duration * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _punch_room_label() -> void:
	room_label.text = "ROOM %d" % current_room_number
	room_label.scale = Vector2(1.22, 1.22)
	var tween := create_tween()
	tween.tween_property(room_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _setup_mountain_parallax() -> void:
	_mountain_a = mountain_bg.get_node("Sprite2D") as Sprite2D
	if _mountain_a == null or _mountain_a.texture == null:
		return
	_mountain_width = _mountain_a.texture.get_width() * _mountain_a.scale.x
	_mountain_b = _mountain_a.duplicate() as Sprite2D
	_mountain_b.flip_h = true
	_mountain_b.position.x = _mountain_a.position.x - _mountain_width
	mountain_bg.add_child(_mountain_b)


func _update_mountain_parallax(delta: float) -> void:
	if _mountain_a == null or _mountain_b == null:
		return
	var shift := 28.0 * _world_speed_mult * delta
	_mountain_a.position.x += shift
	_mountain_b.position.x += shift

	if _mountain_a.position.x - _mountain_width * 0.5 > 1200.0:
		_mountain_a.position.x = _mountain_b.position.x - _mountain_width
	if _mountain_b.position.x - _mountain_width * 0.5 > 1200.0:
		_mountain_b.position.x = _mountain_a.position.x - _mountain_width


func _setup_rail_track() -> void:
	var track := Node2D.new()
	track.name = "RailTrack"
	track.z_index = 2

	# Continuous steel rail
	var rail := Polygon2D.new()
	rail.polygon = PackedVector2Array([
		Vector2(0, TRACK_Y),
		Vector2(640, TRACK_Y),
		Vector2(640, TRACK_Y + 4),
		Vector2(0, TRACK_Y + 4),
	])
	rail.color = Color(0.12, 0.12, 0.12, 1.0)
	track.add_child(rail)

	# Scrolling railroad ties
	var count := int(ceil(680.0 / TIE_SPACING)) + 1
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
		if tie.position.x > 660.0:
			tie.position.x -= wrap_span


func _setup_speed_streaks() -> void:
	var streaks := Node2D.new()
	streaks.name = "SpeedStreaks"
	streaks.z_index = 1

	var configs := [
		Vector3(80.0, 120.0, 60.0),
		Vector3(340.0, 95.0, 90.0),
		Vector3(540.0, 435.0, 75.0),
		Vector3(190.0, 452.0, 50.0),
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
		if streak.position.x > 680.0:
			streak.position.x = -120.0


func _spawn_room(room_num: int, x_pos: float) -> TrainRoom:
	var room := TRAIN_ROOM_SCENE.instantiate() as TrainRoom
	room.setup(room_num)
	room.position = Vector2(x_pos, ROOM_CENTER.y)
	rooms_container.add_child(room)
	return room


func _on_next_room_button_pressed() -> void:
	SFX.play_click()
	next_room()
