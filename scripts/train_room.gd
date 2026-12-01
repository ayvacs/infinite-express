extends Node2D
class_name TrainRoom

const ROOM_WIDTH: float = 440.0
const ROOM_SPACING: float = 476.0
const FLOOR_Y: float = 72.0

var room_number: int = 1

var _time: float = 0.0
var _base_y: float = 0.0
var _player_node: Node2D
var _player_head: Node2D
var _player_visor: Polygon2D
var _player_scarf: Polygon2D
var _enemy_nodes: Array[Node2D] = []
var _enemy_heads: Array[Node2D] = []
var _enemy_eyes: Array[Polygon2D] = []
var _wheel_nodes: Array[Node2D] = []
var _blink_timer: float = 2.4
var _enemy_blink_timers: Array[float] = [1.2, 2.5, 3.1]
var _is_running: bool = false


func setup(number: int) -> void:
	room_number = number


func _ready() -> void:
	_base_y = position.y
	_build_car_visuals()
	_spawn_player()
	_spawn_enemies()


func _process(delta: float) -> void:
	_time += delta

	# suspension bobbing
	var rail_phase := _time * 5.2 + float(room_number) * 0.9
	var clack := pow(maxf(0.0, sin(rail_phase)), 6.0) * 2.2
	position.y = _base_y + sin(rail_phase * 0.5) * 1.2 - clack
	rotation_degrees = sin(rail_phase * 0.35) * 0.35

	# wheel rotation
	for wheel in _wheel_nodes:
		wheel.rotation -= delta * 14.0

	# Player idle or running stride
	if is_instance_valid(_player_node) and _player_node.visible:
		if _is_running:
			var stride := absf(sin(_time * 22.0))
			_player_node.position.y = FLOOR_Y - stride * 7.0
			_player_node.rotation_degrees = 11.0
			_player_node.scale = Vector2(1.04, 0.96 + stride * 0.06)
			_player_head.position.y = stride * 1.5
		else:
			var breath := sin(_time * 3.1)
			_player_node.position.y = FLOOR_Y
			_player_node.rotation_degrees = 0.0
			_player_node.scale = Vector2(1.0 - breath * 0.02, 1.0 + breath * 0.03)
			_player_head.position.y = breath * 1.4
		_animate_scarf()
		_update_player_blink(delta)

	for i in range(_enemy_nodes.size()):
		var enemy := _enemy_nodes[i]
		if not is_instance_valid(enemy):
			continue
		var phase := float(i) * 1.5 + float(room_number) * 0.7
		var sway := sin(_time * 2.8 + phase)
		var pulse := cos(_time * 3.4 + phase)
		enemy.scale = Vector2(1.0 - pulse * 0.025, 1.0 + pulse * 0.035)
		enemy.rotation_degrees = sway * 1.8
		_enemy_heads[i].position.y = pulse * 1.5
		_update_enemy_blink(i, delta)


func set_player_visible(is_visible: bool) -> void:
	if is_instance_valid(_player_node):
		_player_node.visible = is_visible


func play_run_out() -> void:
	if not is_instance_valid(_player_node):
		return
	_is_running = true
	var tween := create_tween()
	tween.tween_property(_player_node, "position:x", 238.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished


func play_run_in() -> void:
	if not is_instance_valid(_player_node):
		return
	_player_node.visible = true
	_player_node.position.x = -238.0
	_is_running = true
	var tween := create_tween()
	tween.tween_property(_player_node, "position:x", -115.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	_is_running = false
	_player_node.position.y = FLOOR_Y
	_player_node.rotation_degrees = 0.0


func play_enter_anim() -> void:
	for i in range(_enemy_nodes.size()):
		var enemy := _enemy_nodes[i]
		if not is_instance_valid(enemy):
			continue
		var delay := float(i) * 0.06
		var tween := create_tween()
		if delay > 0.0:
			tween.tween_interval(delay)
		tween.tween_property(enemy, "position:y", FLOOR_Y - 12.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(enemy, "position:y", FLOOR_Y, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func play_advance_anim() -> void:
	if not is_instance_valid(_player_node):
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_player_node, "rotation_degrees", 8.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_player_node, "position:y", FLOOR_Y - 14.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().set_parallel(true)
	tween.tween_property(_player_node, "rotation_degrees", 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_player_node, "position:y", FLOOR_Y, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _animate_scarf() -> void:
	if not is_instance_valid(_player_scarf):
		return
	var w1 := sin(_time * 9.0) * 3.5
	var w2 := cos(_time * 11.5) * 4.5
	_player_scarf.polygon = PackedVector2Array([
		Vector2(-8, -53),
		Vector2(-24, -50 + w1),
		Vector2(-38, -44 + w2),
		Vector2(-34, -37 + w2),
		Vector2(-20, -43 + w1),
		Vector2(-8, -46),
	])


func _update_player_blink(delta: float) -> void:
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.2, 4.5)
		if is_instance_valid(_player_visor):
			_player_visor.scale.y = 0.2
			var tween := create_tween()
			tween.tween_interval(0.08)
			tween.tween_property(_player_visor, "scale:y", 1.0, 0.06)


func _update_enemy_blink(index: int, delta: float) -> void:
	_enemy_blink_timers[index] -= delta
	if _enemy_blink_timers[index] <= 0.0:
		_enemy_blink_timers[index] = randf_range(1.8, 4.2)
		var eye := _enemy_eyes[index]
		if is_instance_valid(eye):
			eye.scale.y = 0.2
			var tween := create_tween()
			tween.tween_interval(0.07)
			tween.tween_property(eye, "scale:y", 1.0, 0.06)


func _build_car_visuals() -> void:
	var half_w := ROOM_WIDTH * 0.5

	# Outer shell (dark frame)
	_add_rect(Vector2(-half_w - 6, -114), Vector2(ROOM_WIDTH + 12, 224), Color(0.08, 0.08, 0.08, 1.0))

	# Roof cap
	_add_rect(Vector2(-half_w + 8, -124), Vector2(ROOM_WIDTH - 16, 12), Color(0.25, 0.25, 0.25, 1.0))
	_add_rect(Vector2(-120, -130), Vector2(36, 7), Color(0.14, 0.14, 0.14, 1.0))
	_add_rect(Vector2(84, -130), Vector2(36, 7), Color(0.14, 0.14, 0.14, 1.0))

	# Interior back wall
	_add_rect(Vector2(-half_w + 6, -102), Vector2(ROOM_WIDTH - 12, 174), Color(0.48, 0.48, 0.48, 1.0))

	# Windows along upper wall
	for wx in [-135.0, 0.0, 135.0]:
		_add_rect(Vector2(wx - 42, -82), Vector2(84, 58), Color(0.12, 0.12, 0.12, 1.0))
		_add_rect(Vector2(wx - 38, -78), Vector2(76, 50), Color(0.85, 0.85, 0.85, 0.55))

	# Subtle center divider mark on the wall
	#_add_rect(Vector2(-1, -102), Vector2(2, 174), Color(0.28, 0.28, 0.28, 0.5))

	# Floor deck
	_add_rect(Vector2(-half_w + 6, FLOOR_Y), Vector2(ROOM_WIDTH - 12, 26), Color(0.18, 0.18, 0.18, 1.0))
	_add_rect(Vector2(-half_w + 6, FLOOR_Y), Vector2(ROOM_WIDTH - 12, 3), Color(0.85, 0.85, 0.85, 1.0))

	# Couplings (left and right)
	_add_rect(Vector2(-half_w - 22, 78), Vector2(22, 10), Color(0.12, 0.12, 0.12, 1.0))
	_add_rect(Vector2(half_w, 78), Vector2(22, 10), Color(0.12, 0.12, 0.12, 1.0))

	# Wheels
	for wheel_x in [-160.0, -118.0, 118.0, 160.0]:
		var wheel := _create_wheel()
		wheel.position = Vector2(wheel_x, 114)
		add_child(wheel)
		_wheel_nodes.append(wheel)


func _spawn_player() -> void:
	var player := Node2D.new()
	player.name = "Player"
	player.position = Vector2(-115.0, FLOOR_Y)

	# Trailing scarf animated in _process
	var scarf := Polygon2D.new()
	scarf.color = Color(0.85, 0.85, 0.85, 1.0)
	player.add_child(scarf)
	_player_scarf = scarf

	# Body (light-toned cloak/torso)
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-16, 0),
		Vector2(16, 0),
		Vector2(12, -52),
		Vector2(-12, -52),
	])
	body.color = Color(0.92, 0.92, 0.92, 1.0)
	player.add_child(body)

	# Inner vest/shadow for contrast
	var vest := Polygon2D.new()
	vest.polygon = PackedVector2Array([
		Vector2(-7, 0),
		Vector2(7, 0),
		Vector2(5, -46),
		Vector2(-5, -46),
	])
	vest.color = Color(0.15, 0.15, 0.15, 1.0)
	player.add_child(vest)

	# Head
	var head_group := Node2D.new()
	var head := Polygon2D.new()
	head.polygon = PackedVector2Array([
		Vector2(-10, -56),
		Vector2(10, -56),
		Vector2(10, -76),
		Vector2(-10, -76),
	])
	head.color = Color(0.95, 0.95, 0.95, 1.0)
	head_group.add_child(head)

	# Eye/visor facing right toward enemies
	var visor := Polygon2D.new()
	visor.position = Vector2(5, -66.5)
	visor.polygon = PackedVector2Array([
		Vector2(-4, -2.5),
		Vector2(4, -2.5),
		Vector2(4, 2.5),
		Vector2(-4, 2.5),
	])
	visor.color = Color(0.08, 0.08, 0.08, 1.0)
	head_group.add_child(visor)

	player.add_child(head_group)
	add_child(player)

	_player_node = player
	_player_head = head_group
	_player_visor = visor


func _spawn_enemies() -> void:
	var enemy_positions: Array[float] = [55.0, 115.0, 175.0]
	for i in range(enemy_positions.size()):
		var enemy := Node2D.new()
		enemy.name = "Enemy%d" % (i + 1)
		enemy.position = Vector2(enemy_positions[i], FLOOR_Y)

		# Dark silhouette body
		var height_offset := float(i % 2) * 5.0
		var body := Polygon2D.new()
		body.polygon = PackedVector2Array([
			Vector2(-15, 0),
			Vector2(15, 0),
			Vector2(11, -50 - height_offset),
			Vector2(-11, -50 - height_offset),
		])
		body.color = Color(0.1, 0.1, 0.1, 1.0)
		enemy.add_child(body)

		# Head group
		var head_group := Node2D.new()
		var head := Polygon2D.new()
		head.polygon = PackedVector2Array([
			Vector2(-10, -52 - height_offset),
			Vector2(10, -52 - height_offset),
			Vector2(6, -74 - height_offset),
			Vector2(-6, -74 - height_offset),
		])
		head.color = Color(0.14, 0.14, 0.14, 1.0)
		head_group.add_child(head)

		# Bright eye facing left toward player
		var eye := Polygon2D.new()
		eye.position = Vector2(-5, -63 - height_offset)
		eye.polygon = PackedVector2Array([
			Vector2(-3, -2),
			Vector2(3, -2),
			Vector2(3, 2),
			Vector2(-3, 2),
		])
		eye.color = Color(0.95, 0.95, 0.95, 1.0)
		head_group.add_child(eye)

		enemy.add_child(head_group)
		add_child(enemy)

		_enemy_nodes.append(enemy)
		_enemy_heads.append(head_group)
		_enemy_eyes.append(eye)


func _create_wheel() -> Node2D:
	var wheel := Node2D.new()
	var pts := PackedVector2Array()
	var radius := 16.0
	for i in range(12):
		var angle := (float(i) / 12.0) * TAU
		pts.append(Vector2(cos(angle), sin(angle)) * radius)

	var rim := Polygon2D.new()
	rim.polygon = pts
	rim.color = Color(0.1, 0.1, 0.1, 1.0)
	wheel.add_child(rim)

	var spoke := Polygon2D.new()
	spoke.polygon = PackedVector2Array([
		Vector2(-12, -2),
		Vector2(12, -2),
		Vector2(12, 2),
		Vector2(-12, 2),
	])
	spoke.color = Color(0.75, 0.75, 0.75, 1.0)
	wheel.add_child(spoke)

	return wheel


func _add_rect(top_left: Vector2, rect_size: Vector2, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		top_left,
		Vector2(top_left.x + rect_size.x, top_left.y),
		top_left + rect_size,
		Vector2(top_left.x, top_left.y + rect_size.y),
	])
	poly.color = color
	add_child(poly)
	return poly
