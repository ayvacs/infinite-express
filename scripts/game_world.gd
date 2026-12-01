extends Node2D

const TRAIN_ROOM_SCENE: PackedScene = preload("res://scenes/train_room.tscn")
const ROOM_CENTER := Vector2(320.0, 275.0)

var current_room_number: int = 0
var _prev_room: TrainRoom = null
var _current_room: TrainRoom = null
var _next_room: TrainRoom = null
var _is_transitioning: bool = false
var _game_started: bool = false

@onready var menu_container: CanvasLayer = $MenuContainer
@onready var game_name: Control = $MenuContainer/GameName
@onready var start_button: Button = $MenuContainer/Start
@onready var leave_button: Button = $MenuContainer/Leave
@onready var train_butt: StaticBody2D = $TrainButt
@onready var train_sprite: Sprite2D = $TrainButt/Train1
@onready var rooms_container: Node2D = $RoomsContainer
@onready var game_hud: CanvasLayer = $GameHUD
@onready var room_label: Label = $GameHUD/RoomLabel
@onready var next_room_button: Button = $GameHUD/NextRoomButton


func _ready() -> void:
	game_hud.visible = false
	next_room_button.disabled = true


func start_game() -> void:
	if _game_started:
		return
	_game_started = true
	_is_transitioning = true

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


func next_room() -> void:
	if _is_transitioning or _current_room == null:
		return
	_is_transitioning = true
	next_room_button.disabled = true

	var departing_prev := _prev_room
	var old_current := _current_room
	var old_next := _next_room

	current_room_number += 1
	var new_next := _spawn_room(current_room_number + 1, ROOM_CENTER.x + TrainRoom.ROOM_SPACING * 2.0)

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

	room_label.text = "ROOM %d" % current_room_number
	next_room_button.disabled = false
	_is_transitioning = false


func _spawn_room(room_num: int, x_pos: float) -> TrainRoom:
	var room := TRAIN_ROOM_SCENE.instantiate() as TrainRoom
	room.setup(room_num)
	room.position = Vector2(x_pos, ROOM_CENTER.y)
	rooms_container.add_child(room)
	return room


func _on_next_room_button_pressed() -> void:
	next_room()
