@tool
extends Node2D
class_name TrainRoom

signal all_enemies_defeated
signal player_hit

const SYNE_FONT: FontFile = preload("res://assets/SyneMono-Regular.ttf")
const VALID_KEYS: Array[String] = ["W", "A", "S", "D", "I", "J", "K", "L"]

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
var _player_y_base: float = FLOOR_Y

var _combat_active: bool = false
var _enemy_keys: Array[String] = []
var _enemy_remaining: Array[int] = []
var _enemy_alive: Array[bool] = [true, true, true]
var _enemy_key_badges: Array[Panel] = []
var _enemy_badge_base_pos: Array[Vector2] = []
var _enemy_key_labels: Array[RichTextLabel] = []
var _enemy_count_labels: Array[Label] = []
var _enemy_bars: Array[Polygon2D] = []
var _enemy_attack_timers: Array[float] = []
var _enemy_attack_durations: Array[float] = []


func setup(number: int) -> void:
    room_number = number


func _ready() -> void:
    _base_y = position.y
    _build_car_visuals()
    _spawn_player()
    _spawn_enemies()


func _process(delta: float) -> void:
    if Engine.is_editor_hint():
        return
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
            _player_node.position.y = _player_y_base - stride * 7.0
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
        if not is_instance_valid(enemy) or not _enemy_alive[i]:
            continue
        var phase := float(i) * 1.5 + float(room_number) * 0.7
        var sway := sin(_time * 2.8 + phase)
        var pulse := cos(_time * 3.4 + phase)
        enemy.scale = Vector2(1.0 - pulse * 0.025, 1.0 + pulse * 0.035)
        enemy.rotation_degrees = sway * 1.8
        _enemy_heads[i].position.y = pulse * 1.5
        _update_enemy_blink(i, delta)

        if _combat_active:
            _enemy_attack_timers[i] -= delta
            var progress := clampf(1.0 - (_enemy_attack_timers[i] / _enemy_attack_durations[i]), 0.0, 1.0)
            if is_instance_valid(_enemy_bars[i]):
                _enemy_bars[i].scale.x = progress
                var bar_bg := _enemy_bars[i].get_parent() as Polygon2D
                if is_instance_valid(bar_bg):
                    if progress >= 0.72:
                        bar_bg.scale.y = 1.0 + absf(sin(_time * 26.0)) * 0.75
                    else:
                        bar_bg.scale.y = 1.0
            if _enemy_attack_timers[i] <= 0.0:
                _trigger_enemy_attack(i)
                break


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
    _player_y_base = FLOOR_Y
    _is_running = true
    var tween := create_tween()
    tween.tween_property(_player_node, "position:x", -115.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    await tween.finished
    _is_running = false
    _player_node.position.y = FLOOR_Y
    _player_node.rotation_degrees = 0.0


func play_hop_onto_train() -> void:
    if not is_instance_valid(_player_node):
        return
    _player_node.visible = true
    _player_node.position = Vector2(-355.0, 126.0)
    _player_y_base = 126.0
    _is_running = true

    # Run along the track from the left side of the screen up to the car
    var run_tween := create_tween()
    run_tween.tween_property(_player_node, "position:x", -245.0, 0.34).set_trans(Tween.TRANS_LINEAR)
    await run_tween.finished

    # Hop up onto the train car deck
    SFX.play_whoosh()
    var hop_x := create_tween()
    hop_x.tween_property(_player_node, "position:x", -115.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

    var hop_y := create_tween()
    hop_y.tween_property(self, "_player_y_base", FLOOR_Y - 28.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    hop_y.tween_property(self, "_player_y_base", FLOOR_Y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    await hop_x.finished

    _is_running = false
    _player_y_base = FLOOR_Y
    _player_node.position.y = FLOOR_Y
    _player_node.rotation_degrees = 0.0


func start_combat() -> void:
    _combat_active = true
    _refresh_enemy_prompts()


func stop_combat() -> void:
    _combat_active = false


func handle_key_press(key_str: String) -> void:
    if not _combat_active:
        return

    var target_idx := -1
    for i in range(_enemy_nodes.size()):
        if _enemy_alive[i] and _enemy_keys[i] == key_str:
            target_idx = i
            break

    if target_idx == -1:
        _play_wrong_key_feedback()
        return

    _enemy_remaining[target_idx] -= 1
    if _enemy_remaining[target_idx] > 0:
        _maybe_shift_enemy_key(target_idx)
    _play_hit_enemy_feedback(target_idx)

    if _enemy_remaining[target_idx] <= 0:
        _defeat_enemy(target_idx)
        var any_alive := false
        for alive in _enemy_alive:
            if alive:
                any_alive = true
                break
        if not any_alive:
            _combat_active = false
            SFX.play_clear()
            var timer := get_tree().create_timer(0.22)
            await timer.timeout
            all_enemies_defeated.emit()


func _play_hit_enemy_feedback(index: int) -> void:
    if _enemy_remaining[index] > 0:
        SFX.play_hit()
    # Player quick lunge toward enemy
    if is_instance_valid(_player_node):
        var p_tween := create_tween()
        p_tween.tween_property(_player_node, "position:x", -90.0, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        p_tween.tween_property(_player_node, "position:x", -115.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

    # Pop the key circle and update remaining count
    if is_instance_valid(_enemy_key_badges[index]):
        var badge := _enemy_key_badges[index]
        badge.scale = Vector2(1.28, 1.28)
        var b_tween := create_tween()
        b_tween.tween_property(badge, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

    _refresh_enemy_prompts()

    # Brief hit recoil on living enemy
    if _enemy_remaining[index] > 0 and is_instance_valid(_enemy_nodes[index]):
        var enemy := _enemy_nodes[index]
        var base_x := enemy.position.x
        var e_tween := create_tween()
        e_tween.tween_property(enemy, "position:x", base_x + 8.0, 0.04)
        e_tween.tween_property(enemy, "position:x", base_x, 0.08)


func _defeat_enemy(index: int) -> void:
    _enemy_alive[index] = false
    SFX.play_defeat()
    var enemy := _enemy_nodes[index]
    if is_instance_valid(_enemy_key_badges[index]):
        _enemy_key_badges[index].visible = false
    if is_instance_valid(_enemy_count_labels[index]):
        _enemy_count_labels[index].visible = false
    if is_instance_valid(_enemy_bars[index]):
        _enemy_bars[index].get_parent().visible = false

    # Enemy knockback and fade
    if is_instance_valid(enemy):
        var e_tween := create_tween().set_parallel(true)
        e_tween.tween_property(enemy, "position:x", enemy.position.x + 28.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        e_tween.tween_property(enemy, "rotation_degrees", 25.0, 0.18)
        e_tween.tween_property(enemy, "modulate:a", 0.0, 0.2)
        e_tween.chain().tween_callback(func() -> void:
            if is_instance_valid(enemy):
                enemy.visible = false
        )


func _trigger_enemy_attack(index: int) -> void:
    _combat_active = false
    for i in range(_enemy_nodes.size()):
        if i < _enemy_key_badges.size() and is_instance_valid(_enemy_key_badges[i]):
            _enemy_key_badges[i].visible = false
        if i < _enemy_count_labels.size() and is_instance_valid(_enemy_count_labels[i]):
            _enemy_count_labels[i].visible = false
        if i < _enemy_bars.size() and is_instance_valid(_enemy_bars[i]):
            _enemy_bars[i].get_parent().visible = false

    var enemy := _enemy_nodes[index]
    if is_instance_valid(enemy):
        var e_tween := create_tween()
        e_tween.tween_property(enemy, "position:x", -82.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        await e_tween.finished

    if is_instance_valid(_player_node):
        var p_tween := create_tween().set_parallel(true)
        p_tween.tween_property(_player_node, "position:x", -155.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        p_tween.tween_property(_player_node, "rotation_degrees", -35.0, 0.16)
        p_tween.tween_property(_player_node, "modulate:a", 0.35, 0.16)

    player_hit.emit()


func _maybe_shift_enemy_key(index: int) -> void:
    if room_number < 3:
        return
    var shift_chance := clampf(0.18 + float(room_number - 3) * 0.06, 0.0, 0.60)
    if randf() > shift_chance:
        return

    var used_keys: Array[String] = []
    for i in range(_enemy_keys.size()):
        if _enemy_alive[i]:
            used_keys.append(_enemy_keys[i])

    var candidates: Array[String] = []
    for key in VALID_KEYS:
        if not used_keys.has(key):
            candidates.append(key)

    if candidates.is_empty():
        return

    var new_key: String = candidates[randi() % candidates.size()]
    _enemy_keys[index] = new_key
    _enemy_attack_timers[index] = minf(_enemy_attack_durations[index], _enemy_attack_timers[index] + 0.25)
    SFX.play_shift()
    if index < _enemy_key_labels.size() and is_instance_valid(_enemy_key_labels[index]):
        _enemy_key_labels[index].text = "[b]%s[/b]" % new_key
    if index < _enemy_key_badges.size() and is_instance_valid(_enemy_key_badges[index]):
        var badge := _enemy_key_badges[index]
        var base_pos := _enemy_badge_base_pos[index]
        badge.modulate = Color(0.15, 0.15, 0.15, 1.0)
        var b_tween := create_tween()
        b_tween.tween_property(badge, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.16)

        var shake_tween := create_tween()
        for step in [
            [Vector2(-6, -2), -12.0],
            [Vector2(6, 2), 12.0],
            [Vector2(-4, 1), -8.0],
            [Vector2(4, -1), 6.0],
            [Vector2.ZERO, 0.0],
        ]:
            shake_tween.tween_property(badge, "position", base_pos + step[0], 0.032)
            shake_tween.parallel().tween_property(badge, "rotation_degrees", step[1], 0.032)


func _play_wrong_key_feedback() -> void:
    SFX.play_wrong()
    if is_instance_valid(_player_node):
        var base_x := -115.0
        var tween := create_tween()
        tween.tween_property(_player_node, "position:x", base_x - 6.0, 0.04)
        tween.tween_property(_player_node, "position:x", base_x + 6.0, 0.04)
        tween.tween_property(_player_node, "position:x", base_x, 0.04)

    var penalty := 0.48 + minf(0.27, float(room_number - 1) * 0.03)
    for i in range(_enemy_attack_timers.size()):
        if _enemy_alive[i]:
            _enemy_attack_timers[i] = maxf(0.05, _enemy_attack_timers[i] - penalty)


func _refresh_enemy_prompts() -> void:
    for i in range(_enemy_nodes.size()):
        var show_prompt := _combat_active and _enemy_alive[i]
        if i < _enemy_key_badges.size() and is_instance_valid(_enemy_key_badges[i]):
            _enemy_key_badges[i].visible = show_prompt
        if i < _enemy_count_labels.size() and is_instance_valid(_enemy_count_labels[i]):
            _enemy_count_labels[i].visible = show_prompt
            if show_prompt:
                _enemy_count_labels[i].text = "x%d" % _enemy_remaining[i]
        if i < _enemy_bars.size() and is_instance_valid(_enemy_bars[i]):
            var bar_bg := _enemy_bars[i].get_parent()
            if is_instance_valid(bar_bg):
                bar_bg.visible = show_prompt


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

    # Outer shell (dark frame) with beveled upper corner trim
    _add_rect(Vector2(-half_w - 6, -114), Vector2(ROOM_WIDTH + 12, 218), Color(0.08, 0.08, 0.08, 1.0))
    _add_rect(Vector2(-half_w - 4, -112), Vector2(ROOM_WIDTH + 8, 4), Color(0.24, 0.24, 0.24, 1.0))

    # Stepped clerestory roof, ribs, vents, and roof conduit
    _add_rect(Vector2(-half_w + 4, -124), Vector2(ROOM_WIDTH - 8, 11), Color(0.22, 0.22, 0.22, 1.0))
    _add_rect(Vector2(-half_w + 10, -124), Vector2(ROOM_WIDTH - 20, 2), Color(0.55, 0.55, 0.55, 1.0))
    _add_rect(Vector2(-half_w + 44, -132), Vector2(ROOM_WIDTH - 88, 9), Color(0.16, 0.16, 0.16, 1.0))
    _add_rect(Vector2(-half_w + 48, -132), Vector2(ROOM_WIDTH - 96, 2), Color(0.45, 0.45, 0.45, 1.0))
    for vx in [-145.0, -55.0, 55.0, 145.0]:
        _add_rect(Vector2(vx - 14, -137), Vector2(28, 6), Color(0.12, 0.12, 0.12, 1.0))
        _add_rect(Vector2(vx - 10, -139), Vector2(20, 2), Color(0.6, 0.6, 0.6, 1.0))
    # Roof rib seams
    for rx in range(-180, 181, 45):
        _add_rect(Vector2(float(rx), -124), Vector2(2, 10), Color(0.12, 0.12, 0.12, 1.0))

    # Interior back wall
    _add_rect(Vector2(-half_w + 6, -102), Vector2(ROOM_WIDTH - 12, 174), Color(0.46, 0.46, 0.46, 1.0))

    # Upper wall trim & overhead luggage racks
    _add_rect(Vector2(-half_w + 6, -102), Vector2(ROOM_WIDTH - 12, 10), Color(0.32, 0.32, 0.32, 1.0))
    _add_rect(Vector2(-175, -90), Vector2(350, 2), Color(0.72, 0.72, 0.72, 1.0))
    for bx in [-165.0, -70.0, 70.0, 165.0]:
        _add_rect(Vector2(bx - 1, -90), Vector2(2, 7), Color(0.22, 0.22, 0.22, 1.0))

    # Wainscoting & dado rail along lower interior wall
    _add_rect(Vector2(-half_w + 6, 14), Vector2(ROOM_WIDTH - 12, 58), Color(0.34, 0.34, 0.34, 1.0))
    _add_rect(Vector2(-half_w + 6, 11), Vector2(ROOM_WIDTH - 12, 4), Color(0.20, 0.20, 0.20, 1.0))
    for px in range(-175, 176, 28):
        _add_rect(Vector2(float(px), 18), Vector2(20, 48), Color(0.39, 0.39, 0.39, 1.0))
        _add_rect(Vector2(float(px) + 2, 20), Vector2(16, 44), Color(0.31, 0.31, 0.31, 1.0))

    # Detailed mullioned windows with transom bar, valance, and glass glare
    for wx in [-126.0, 0.0, 126.0]:
        _add_rect(Vector2(wx - 44, -82), Vector2(88, 62), Color(0.11, 0.11, 0.11, 1.0))
        _add_rect(Vector2(wx - 40, -78), Vector2(80, 54), Color(0.82, 0.82, 0.82, 0.52))
        # Top transom & valance
        _add_rect(Vector2(wx - 40, -78), Vector2(80, 9), Color(0.22, 0.22, 0.22, 0.85))
        _add_rect(Vector2(wx - 40, -66), Vector2(80, 3), Color(0.14, 0.14, 0.14, 1.0))
        # Vertical center mullion
        _add_rect(Vector2(wx - 1.5, -78), Vector2(3, 54), Color(0.14, 0.14, 0.14, 1.0))
        # Diagonal glass reflection streaks
        _add_poly([
            Vector2(wx - 32, -62),
            Vector2(wx - 22, -62),
            Vector2(wx - 34, -28),
            Vector2(wx - 38, -28),
        ], Color(0.95, 0.95, 0.95, 0.35))
        _add_poly([
            Vector2(wx + 12, -62),
            Vector2(wx + 18, -62),
            Vector2(wx + 6, -28),
            Vector2(wx + 1, -28),
        ], Color(0.95, 0.95, 0.95, 0.25))
        # Window sill
        _add_rect(Vector2(wx - 46, -20), Vector2(92, 4), Color(0.22, 0.22, 0.22, 1.0))

    # Vertical grab poles & hanging ceiling lamps between windows
    for lx in [-63.0, 63.0]:
        _add_rect(Vector2(lx - 1.5, -102), Vector2(3, 174), Color(0.26, 0.26, 0.26, 0.75))
        # Ceiling lamp fixture
        _add_rect(Vector2(lx - 1, -102), Vector2(2, 10), Color(0.12, 0.12, 0.12, 1.0))
        _add_rect(Vector2(lx - 7, -92), Vector2(14, 4), Color(0.16, 0.16, 0.16, 1.0))
        _add_rect(Vector2(lx - 4, -88), Vector2(8, 5), Color(0.92, 0.92, 0.92, 0.9))

    # End vestibule sliding doors (left and right)
    for side: float in [-1.0, 1.0]:
        var door_x := side * (half_w - 22.0) - 14.0
        _add_rect(Vector2(door_x, -86), Vector2(28, 158), Color(0.20, 0.20, 0.20, 1.0))
        _add_rect(Vector2(door_x + 3, -83), Vector2(22, 152), Color(0.30, 0.30, 0.30, 1.0))
        # Door porthole window
        _add_rect(Vector2(door_x + 7, -68), Vector2(14, 34), Color(0.10, 0.10, 0.10, 1.0))
        _add_rect(Vector2(door_x + 9, -66), Vector2(10, 30), Color(0.75, 0.75, 0.75, 0.5))
        # Door handle
        var handle_x := door_x + (18.0 if side < 0.0 else 6.0)
        _add_rect(Vector2(handle_x, -8), Vector2(4, 14), Color(0.80, 0.80, 0.80, 1.0))

    # Floor deck & threshold trim
    _add_rect(Vector2(-half_w + 6, FLOOR_Y), Vector2(ROOM_WIDTH - 12, 22), Color(0.18, 0.18, 0.18, 1.0))
    _add_rect(Vector2(-half_w + 6, FLOOR_Y), Vector2(ROOM_WIDTH - 12, 3), Color(0.85, 0.85, 0.85, 1.0))

    # Heavy underframe chassis I-beam, rivets, and air-brake equipment
    _add_rect(Vector2(-half_w - 4, 94), Vector2(ROOM_WIDTH + 8, 12), Color(0.11, 0.11, 0.11, 1.0))
    _add_rect(Vector2(-half_w - 4, 94), Vector2(ROOM_WIDTH + 8, 2), Color(0.36, 0.36, 0.36, 1.0))
    _add_rect(Vector2(-half_w - 4, 104), Vector2(ROOM_WIDTH + 8, 2), Color(0.26, 0.26, 0.26, 1.0))
    for rvx in range(-208, 209, 16):
        _add_rect(Vector2(float(rvx), 99), Vector2(2, 2), Color(0.65, 0.65, 0.65, 1.0))
    # Under-car battery box & air reservoir tank
    _add_rect(Vector2(-68, 106), Vector2(56, 16), Color(0.14, 0.14, 0.14, 1.0))
    _add_rect(Vector2(-64, 109), Vector2(48, 10), Color(0.22, 0.22, 0.22, 1.0))
    _add_rect(Vector2(12, 107), Vector2(52, 12), Color(0.16, 0.16, 0.16, 1.0))
    _add_rect(Vector2(16, 109), Vector2(44, 3), Color(0.38, 0.38, 0.38, 1.0))

    # Accordion gangway bellows & heavy knuckle couplings (left and right)
    for side: float in [-1.0, 1.0]:
        var edge_x := side * half_w
        var dir := side
        for fold in range(3):
            var fx := edge_x + dir * (float(fold) * 6.0)
            if dir < 0.0:
                fx -= 6.0
            var shade := 0.14 if fold % 2 == 0 else 0.24
            _add_rect(Vector2(fx, -78), Vector2(6, 154), Color(shade, shade, shade, 1.0))
        var coupler_x := edge_x - 24.0 if side < 0.0 else edge_x
        _add_rect(Vector2(coupler_x, 82), Vector2(24, 10), Color(0.10, 0.10, 0.10, 1.0))
        _add_rect(Vector2(coupler_x + (2.0 if side < 0.0 else 16.0), 79), Vector2(6, 16), Color(0.28, 0.28, 0.28, 1.0))

    # Bogie (truck) suspension frames & detailed wheels
    for bogie_x in [-139.0, 139.0]:
        _add_rect(Vector2(bogie_x - 36, 106), Vector2(72, 10), Color(0.16, 0.16, 0.16, 1.0))
        _add_rect(Vector2(bogie_x - 14, 108), Vector2(28, 12), Color(0.26, 0.26, 0.26, 1.0))
        # Coil spring ribs
        for sy in [110.0, 114.0, 118.0]:
            _add_rect(Vector2(bogie_x - 10, sy), Vector2(20, 2), Color(0.55, 0.55, 0.55, 1.0))

    for wheel_x in [-160.0, -118.0, 118.0, 160.0]:
        var wheel := _create_wheel()
        wheel.position = Vector2(wheel_x, 115)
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
    if room_number <= 0:
        return
    var keys_pool := VALID_KEYS.duplicate()
    keys_pool.shuffle()

    var min_presses := mini(3, 2 + int((room_number - 1) / 4))
    var max_presses := mini(7, 3 + int(room_number / 2))
    var base_duration := maxf(2.15, 4.6 - float(room_number - 1) * 0.22)
    var enemy_positions: Array[float] = [55.0, 115.0, 175.0]

    var rolled_presses: Array[int] = []
    var total_presses: int = 0
    for i in range(enemy_positions.size()):
        var p := randi_range(min_presses, max_presses)
        rolled_presses.append(p)
        total_presses += p

    # factor total room key-press load so high-HP rooms don't create unfair spikes
    var room_load_bonus := float(maxi(0, total_presses - 6)) * 0.22

    for i in range(enemy_positions.size()):
        var enemy := Node2D.new()
        enemy.name = "Enemy%d" % (i + 1)
        enemy.position = Vector2(enemy_positions[i], FLOOR_Y)

        var assigned_key: String = keys_pool[i]
        var required_presses: int = rolled_presses[i]
        var attack_dur := base_duration + float(required_presses - 2) * 0.30 + room_load_bonus + float(i) * 0.28
        _enemy_keys.append(assigned_key)
        _enemy_remaining.append(required_presses)
        _enemy_attack_durations.append(attack_dur)
        _enemy_attack_timers.append(attack_dur)

        # Light-toned body matching player colour palette
        var height_offset := float(i % 2) * 5.0
        var body := Polygon2D.new()
        body.polygon = PackedVector2Array([
            Vector2(-15, 0),
            Vector2(15, 0),
            Vector2(11, -50 - height_offset),
            Vector2(-11, -50 - height_offset),
        ])
        body.color = Color(0.92, 0.92, 0.92, 1.0)
        enemy.add_child(body)

        # Inner vest/shadow matching player
        var vest := Polygon2D.new()
        vest.polygon = PackedVector2Array([
            Vector2(-6, 0),
            Vector2(6, 0),
            Vector2(4, -44 - height_offset),
            Vector2(-4, -44 - height_offset),
        ])
        vest.color = Color(0.15, 0.15, 0.15, 1.0)
        enemy.add_child(vest)

        # Head group
        var head_group := Node2D.new()
        var head := Polygon2D.new()
        head.polygon = PackedVector2Array([
            Vector2(-10, -52 - height_offset),
            Vector2(10, -52 - height_offset),
            Vector2(6, -74 - height_offset),
            Vector2(-6, -74 - height_offset),
        ])
        head.color = Color(0.95, 0.95, 0.95, 1.0)
        head_group.add_child(head)

        # Dark eye/visor facing left toward player
        var eye := Polygon2D.new()
        eye.position = Vector2(-5, -63 - height_offset)
        eye.polygon = PackedVector2Array([
            Vector2(-3, -2),
            Vector2(3, -2),
            Vector2(3, 2),
            Vector2(-3, 2),
        ])
        eye.color = Color(0.08, 0.08, 0.08, 1.0)
        head_group.add_child(eye)

        enemy.add_child(head_group)

        # white circle key badge with crisp dark border and shadow
        # Spaced evenly across the right side of the car so large popups never overlap
        var badge_room_x := -32.0 + float(i) * 86.0
        var badge_local_x := badge_room_x - enemy_positions[i]
        var badge := Panel.new()
        badge.name = "KeyBadge"
        badge.size = Vector2(38, 38)
        var badge_pos := Vector2(badge_local_x, -130.0)
        badge.position = badge_pos
        badge.pivot_offset = badge.size * 0.5
        badge.mouse_filter = Control.MOUSE_FILTER_IGNORE

        var badge_style := StyleBoxFlat.new()
        badge_style.bg_color = Color(1.0, 1.0, 1.0, 1.0)
        badge_style.set_corner_radius_all(19)
        badge_style.corner_detail = 10
        badge_style.set_border_width_all(2)
        badge_style.border_color = Color(0.05, 0.05, 0.05, 1.0)
        badge_style.shadow_color = Color(0.0, 0.0, 0.0, 0.9)
        badge_style.shadow_size = 6
        badge_style.shadow_offset = Vector2(0, 2)
        badge.add_theme_stylebox_override("panel", badge_style)

        var key_label := RichTextLabel.new()
        key_label.name = "KeyLabel"
        key_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        key_label.add_theme_font_override("normal_font", SYNE_FONT)
        key_label.add_theme_font_size_override("normal_font_size", 22)
        key_label.add_theme_color_override("default_color", Color(0.03, 0.03, 0.03, 1.0))
        key_label.bbcode_enabled = true
        key_label.text = "[b]%s[/b]" % assigned_key
        key_label.fit_content = false
        key_label.scroll_active = false
        badge.add_child(key_label)
        enemy.add_child(badge)

        # Remaining press count label next to the circle
        var count_label := Label.new()
        count_label.name = "CountLabel"
        count_label.position = Vector2(badge_local_x + 41.0, -124.0)
        count_label.size = Vector2(36, 26)
        count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
        count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        count_label.add_theme_font_override("font", SYNE_FONT)
        count_label.add_theme_font_size_override("font_size", 17)
        count_label.add_theme_color_override("font_color", Color(0.97, 0.97, 0.97, 1.0))
        count_label.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.03, 1.0))
        count_label.add_theme_constant_override("outline_size", 8)
        count_label.text = "x%d" % required_presses
        enemy.add_child(count_label)

        # Attack timer bar above enemy head
        var bar_bg := Polygon2D.new()
        bar_bg.position = Vector2(-18, -86 - height_offset)
        bar_bg.polygon = PackedVector2Array([
            Vector2(0, 0),
            Vector2(36, 0),
            Vector2(36, 4),
            Vector2(0, 4),
        ])
        bar_bg.color = Color(0.12, 0.12, 0.12, 1.0)
        var bar_fill := Polygon2D.new()
        bar_fill.polygon = PackedVector2Array([
            Vector2(0, 0),
            Vector2(36, 0),
            Vector2(36, 4),
            Vector2(0, 4),
        ])
        bar_fill.scale.x = 0.0
        bar_fill.color = Color(0.95, 0.95, 0.95, 1.0)
        bar_bg.add_child(bar_fill)
        enemy.add_child(bar_bg)

        add_child(enemy)

        _enemy_nodes.append(enemy)
        _enemy_heads.append(head_group)
        _enemy_eyes.append(eye)
        _enemy_key_badges.append(badge)
        _enemy_badge_base_pos.append(badge_pos)
        _enemy_key_labels.append(key_label)
        _enemy_count_labels.append(count_label)
        _enemy_bars.append(bar_fill)

    _refresh_enemy_prompts()


func _create_wheel() -> Node2D:
    var wheel := Node2D.new()
    var pts := PackedVector2Array()
    var inner_pts := PackedVector2Array()
    var radius := 16.0
    var inner_radius := 11.5
    for i in range(16):
        var angle := (float(i) / 16.0) * TAU
        var dir := Vector2(cos(angle), sin(angle))
        pts.append(dir * radius)
        inner_pts.append(dir * inner_radius)

    var rim := Polygon2D.new()
    rim.polygon = pts
    rim.color = Color(0.08, 0.08, 0.08, 1.0)
    wheel.add_child(rim)

    var dish := Polygon2D.new()
    dish.polygon = inner_pts
    dish.color = Color(0.24, 0.24, 0.24, 1.0)
    wheel.add_child(dish)

    for rot_deg in [0.0, 45.0, 90.0, 135.0]:
        var spoke := Polygon2D.new()
        spoke.polygon = PackedVector2Array([
            Vector2(-11, -1.5),
            Vector2(11, -1.5),
            Vector2(11, 1.5),
            Vector2(-11, 1.5),
        ])
        spoke.rotation_degrees = rot_deg
        spoke.color = Color(0.75, 0.75, 0.75, 1.0)
        wheel.add_child(spoke)

    var hub := Polygon2D.new()
    hub.polygon = PackedVector2Array([
        Vector2(-3.5, -3.5),
        Vector2(3.5, -3.5),
        Vector2(3.5, 3.5),
        Vector2(-3.5, 3.5),
    ])
    hub.color = Color(0.92, 0.92, 0.92, 1.0)
    wheel.add_child(hub)

    return wheel


func _add_poly(points: Array[Vector2], color: Color) -> Polygon2D:
    var poly := Polygon2D.new()
    poly.polygon = PackedVector2Array(points)
    poly.color = color
    add_child(poly)
    return poly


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
