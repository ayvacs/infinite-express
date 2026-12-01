extends Node2D
class_name TrainRoom

const ROOM_WIDTH: float = 440.0
const ROOM_SPACING: float = 476.0
const FLOOR_Y: float = 72.0

var room_number: int = 1

var _time: float = 0.0
var _player_node: Node2D
var _enemy_nodes: Array[Node2D] = []
var _wheel_nodes: Array[Node2D] = []
var _base_y: float = 0.0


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
	position.y = _base_y + sin(_time * 4.5 + float(room_number)) * 1.5

	# wheel rotation
	for wheel in _wheel_nodes:
		wheel.rotation += delta * 10.0

	# player idle animation
	if is_instance_valid(_player_node):
		_player_node.position.y = FLOOR_Y + sin(_time * 3.0) * 2.0
		_player_node.scale.y = 1.0 + sin(_time * 3.0) * 0.025

	# enemy idle animations (phase-offset)
	for i in range(_enemy_nodes.size()):
		var enemy := _enemy_nodes[i]
		if is_instance_valid(enemy):
			var phase := float(i) * 1.4 + float(room_number) * 0.7
			enemy.position.y = FLOOR_Y + sin(_time * 3.2 + phase) * 2.0
			enemy.scale.y = 1.0 + cos(_time * 3.2 + phase) * 0.03


func _build_car_visuals() -> void:
	var half_w := ROOM_WIDTH * 0.5

	# Outer shell (dark frame)
	_add_rect(Vector2(-half_w - 6, -114), Vector2(ROOM_WIDTH + 12, 224), Color(0.08, 0.08, 0.08, 1.0))

	# Roof cap
	_add_rect(Vector2(-half_w + 8, -124), Vector2(ROOM_WIDTH - 16, 12), Color(0.25, 0.25, 0.25, 1.0))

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
	var head := Polygon2D.new()
	head.polygon = PackedVector2Array([
		Vector2(-10, -56),
		Vector2(10, -56),
		Vector2(10, -76),
		Vector2(-10, -76),
	])
	head.color = Color(0.95, 0.95, 0.95, 1.0)
	player.add_child(head)

	# Eye/visor facing right toward enemies
	var visor := Polygon2D.new()
	visor.polygon = PackedVector2Array([
		Vector2(1, -69),
		Vector2(9, -69),
		Vector2(9, -64),
		Vector2(1, -64),
	])
	visor.color = Color(0.08, 0.08, 0.08, 1.0)
	player.add_child(visor)

	add_child(player)
	_player_node = player


func _spawn_enemies() -> void:
	var enemy_positions: Array[float] = [55.0, 115.0, 175.0]
	for i in range(enemy_positions.size()):
		var enemy := Node2D.new()
		enemy.name = "Enemy%d" % (i + 1)
		enemy.position = Vector2(enemy_positions[i], FLOOR_Y)

		# Dark silhouette body
		var body := Polygon2D.new()
		body.polygon = PackedVector2Array([
			Vector2(-15, 0),
			Vector2(15, 0),
			Vector2(11, -50),
			Vector2(-11, -50),
		])
		body.color = Color(0.1, 0.1, 0.1, 1.0)
		enemy.add_child(body)

		# Angular head/hood
		var head := Polygon2D.new()
		head.polygon = PackedVector2Array([
			Vector2(-10, -52),
			Vector2(10, -52),
			Vector2(6, -74),
			Vector2(-6, -74),
		])
		head.color = Color(0.14, 0.14, 0.14, 1.0)
		enemy.add_child(head)

		# Bright eye facing left toward player
		var eye := Polygon2D.new()
		eye.polygon = PackedVector2Array([
			Vector2(-8, -65),
			Vector2(-2, -65),
			Vector2(-2, -61),
			Vector2(-8, -61),
		])
		eye.color = Color(0.95, 0.95, 0.95, 1.0)
		enemy.add_child(eye)

		add_child(enemy)
		_enemy_nodes.append(enemy)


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
