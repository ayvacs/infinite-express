extends Node2D

const TRAIN_ROOM_SCENE: PackedScene = preload("res://scenes/train_room.tscn")
const SYNE_FONT: FontFile = preload("res://assets/SyneMono-Regular.ttf")
const ROOM_CENTER := Vector2(320.0, 275.0)
const TITLE_CAR_X: float = 640.0
const TRACK_Y: float = 405.0
const TIE_SPACING: float = 40.0
const KEY_MAP: Dictionary = {
    KEY_W: "W", KEY_A: "A",
    KEY_S: "S", KEY_D: "D",
    KEY_I: "I", KEY_J: "J",
    KEY_K: "K", KEY_L: "L",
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
@onready var itch_button: Button = $MenuContainer/Itch
@onready var credits_button: Button = $MenuContainer/Credits
@onready var mountain_bg: StaticBody2D = $MountainBG
@onready var rooms_container: Node2D = $RoomsContainer
@onready var game_hud: CanvasLayer = $GameHUD
@onready var room_label: Label = $GameHUD/RoomLabel
@onready var next_room_button: Button = $GameHUD/NextRoomButton
@onready var audio_player: AudioStreamPlayer = $AudioStreamPlayer


# Initializes the HUD, scrolling background elements, and the title screen car
func _ready() -> void:
    game_hud.visible = false
    next_room_button.visible = false
    next_room_button.disabled = true
    next_room_button.pivot_offset = next_room_button.size * 0.5
    room_label.pivot_offset = room_label.size * 0.5

    _setup_mountain_parallax()
    _setup_rail_track()
    _setup_speed_streaks()

    # Render only the left half of the first car (Room 1) on the right side of the title screen
    current_room_number = 1
    _current_room = _spawn_room(1, TITLE_CAR_X)
    _current_room.set_player_visible(false)


# Updates the scrolling mountain, track, and speed streak animations each frame
func _process(delta: float) -> void:
    _update_mountain_parallax(delta)
    _update_rail_track(delta)
    _update_speed_streaks(delta)


# Routes combat key presses to the current room and handles the menu toggle shortcut
func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        var key_event := event as InputEventKey
        # Toggle menu visibility with Cmd/Ctrl+5 on the title screen for the purpose of taking screenshots
        if not _game_started and key_event.keycode == KEY_5 and key_event.is_command_or_control_pressed():
            menu_container.visible = not menu_container.visible
            get_viewport().set_input_as_handled()
            return
        if not _game_started or _is_transitioning or _is_dead or _current_room == null:
            return
        if KEY_MAP.has(key_event.keycode):
            _current_room.handle_key_press(KEY_MAP[key_event.keycode])
            get_viewport().set_input_as_handled()


# Transitions from the title screen into the first room and starts combat
func start_game() -> void:
    if _game_started:
        return
    _game_started = true
    _is_transitioning = true
    SFX.play_click()
    SFX.play_whistle()

    start_button.disabled = true
    leave_button.disabled = true
    itch_button.disabled = true
    credits_button.disabled = true

    # Bring Room 2 into view behind Room 1 as Room 1 slides to center
    _next_room = _spawn_room(2, TITLE_CAR_X + TrainRoom.ROOM_SPACING)
    _next_room.set_player_visible(false)
    _surge_world_speed(2.4, 1.5)

    # Fade menu out
    var tween := create_tween().set_parallel(true)
    tween.tween_property(game_name, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
    tween.tween_property(start_button, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
    tween.tween_property(leave_button, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
    tween.tween_property(itch_button, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
    tween.tween_property(credits_button, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
    tween.tween_property(_current_room, "position:x", ROOM_CENTER.x, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
    tween.tween_property(_next_room, "position:x", ROOM_CENTER.x + TrainRoom.ROOM_SPACING, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

    await tween.finished

    menu_container.visible = false
    await _current_room.play_hop_onto_train()
    _current_room.play_enter_anim()

    room_label.text = "ROOM %d" % current_room_number
    game_hud.visible = true

    _is_transitioning = false
    _connect_room_signals(_current_room)
    _current_room.start_combat()


# Advances the player and train cars into the next room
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

    # Hand off the running player to the next room
    old_next.play_run_in()
    _surge_world_speed(2.0, 0.65)
    SFX.play_whoosh()

    # Slide all active cars left by one car width so the next room centers
    var tween := create_tween().set_parallel(true)
    if is_instance_valid(departing_prev):
        tween.tween_property(departing_prev, "position:x", departing_prev.position.x - TrainRoom.ROOM_SPACING, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

    tween.tween_property(old_current, "position:x", ROOM_CENTER.x - TrainRoom.ROOM_SPACING, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
    tween.tween_property(old_next, "position:x", ROOM_CENTER.x, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
    tween.tween_property(new_next, "position:x", ROOM_CENTER.x + TrainRoom.ROOM_SPACING, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

    await tween.finished

    if is_instance_valid(departing_prev):
        departing_prev.queue_free()

    _prev_room = old_current
    _current_room = old_next
    _next_room = new_next

    _current_room.play_enter_anim()
    _punch_room_label()

    _is_transitioning = false
    _connect_room_signals(_current_room)
    _current_room.start_combat()


# Connects room combat outcome signals if not already connected
func _connect_room_signals(room: TrainRoom) -> void:
    if not room.all_enemies_defeated.is_connected(_on_room_cleared):
        room.all_enemies_defeated.connect(_on_room_cleared)
    if not room.player_hit.is_connected(_on_player_died):
        room.player_hit.connect(_on_player_died)


# Advances to the next room when all enemies are defeated
func _on_room_cleared() -> void:
    if not _is_dead:
        next_room()


# Plays the death sequence, displays the 'game over' overlay, and reloads the scene
func _on_player_died() -> void:
    if _is_dead:
        return
    _is_dead = true
    _is_transitioning = true
    next_room_button.disabled = true
    SFX.play_death()

    # Screen shake and slow down train
    var base_rooms_pos := rooms_container.position
    var shake_tween := create_tween()
    for step in [Vector2(-7, 4), Vector2(6, -5), Vector2(-4, 3), Vector2(3, -2), Vector2.ZERO]:
        shake_tween.tween_property(rooms_container, "position", base_rooms_pos + step, 0.045)

    var speed_tween := create_tween()
    speed_tween.tween_property(self, "_world_speed_mult", 0.08, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

    # Hide corner HUD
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


# Temporarily boosts world scroll speed before easing back to the room's resting speed
func _surge_world_speed(peak: float, duration: float) -> void:
    # Base scroll speed scales up by 6% per room, capped at 1.8x
    var resting_speed := 1.0 + minf(0.8, float(maxi(0, current_room_number - 1)) * 0.06)
    var tween := create_tween()
    tween.tween_property(self, "_world_speed_mult", peak, duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "_world_speed_mult", resting_speed, duration * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


# Updates the room counter text and plays a brief scale-in pop animation
func _punch_room_label() -> void:
    room_label.text = "ROOM %d" % current_room_number
    room_label.scale = Vector2(1.22, 1.22)
    var tween := create_tween()
    tween.tween_property(room_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Duplicates and mirrors the mountain sprite to create a seamless horizontal loop
func _setup_mountain_parallax() -> void:
    _mountain_a = mountain_bg.get_node("Sprite2D") as Sprite2D
    if _mountain_a == null or _mountain_a.texture == null:
        return
    _mountain_width = _mountain_a.texture.get_width() * _mountain_a.scale.x
    _mountain_b = _mountain_a.duplicate() as Sprite2D
    # Mirror the second copy so the edges match seamlessly when tiled
    _mountain_b.flip_h = true
    _mountain_b.position.x = _mountain_a.position.x - _mountain_width
    mountain_bg.add_child(_mountain_b)


# Scrolls both mountain sprites and wraps them back behind the other when off-screen
func _update_mountain_parallax(delta: float) -> void:
    if _mountain_a == null or _mountain_b == null:
        return
    var shift := 28.0 * _world_speed_mult * delta
    _mountain_a.position.x += shift
    _mountain_b.position.x += shift

    # Recycle a sprite to the left of the other once its left edge passes x = 1200
    if _mountain_a.position.x - _mountain_width * 0.5 > 1200.0:
        _mountain_a.position.x = _mountain_b.position.x - _mountain_width
    if _mountain_b.position.x - _mountain_width * 0.5 > 1200.0:
        _mountain_b.position.x = _mountain_a.position.x - _mountain_width


# Builds the rail line and populates the pool of scrolling railroad ties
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


# Scrolls railroad ties to the right and wraps them back to the left edge
func _update_rail_track(delta: float) -> void:
    var shift := 280.0 * _world_speed_mult * delta
    var wrap_span := float(_ties.size()) * TIE_SPACING
    for tie in _ties:
        tie.position.x += shift
        if tie.position.x > 660.0:
            tie.position.x -= wrap_span


# Creates horizontal motion-blur streaks from preset position and length configs
func _setup_speed_streaks() -> void:
    var streaks := Node2D.new()
    streaks.name = "SpeedStreaks"
    streaks.z_index = 1

    # Each Vector3 encodes (x, y, length) for a streak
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


# Scrolls speed streaks across the screen and resets them off-screen left
func _update_speed_streaks(delta: float) -> void:
    var shift := 420.0 * _world_speed_mult * delta
    for streak in _streaks:
        streak.position.x += shift
        if streak.position.x > 680.0:
            streak.position.x = -120.0


# Instantiates, configures, and positions a new train room in the container
func _spawn_room(room_num: int, x_pos: float) -> TrainRoom:
    var room := TRAIN_ROOM_SCENE.instantiate() as TrainRoom
    room.setup(room_num)
    room.position = Vector2(x_pos, ROOM_CENTER.y)
    rooms_container.add_child(room)
    return room


# Plays a click sound and triggers advancing to the next room
func _on_next_room_button_pressed() -> void:
    SFX.play_click()
    next_room()


# Opens the page on Itch when the button is pressed
func _on_itch_button_pressed() -> void:
    SFX.play_click()
    OS.shell_open("https://ayvacs.itch.io/infinite-express")

# Opens the credits page on GitHub when the button is pressed
func _on_credits_button_pressed() -> void:
    SFX.play_click()
    OS.shell_open("https://ayvacs.itch.io/infinite-express#:~:text=Credits")
