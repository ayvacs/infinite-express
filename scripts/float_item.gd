extends CanvasItem

var float_distance: float = 4.0 # px
var float_speed: float = 1.5 # px
var tilt_angle: float = 0.0 # deg
var tilt_speed: float = 0.75 # deg

var start_y: float = 0.0
var time_passed: float = 0.0
var _node2d: Node2D
var _control: Control


func _ready() -> void:
    # Determine what kind of object the script is)
	var self_obj: Object = self
	if self_obj is Control:
		_control = self_obj
	elif self_obj is Node2D:
		_node2d = self_obj

	if _control != null:
		# RichTextLabel nodes
		float_distance = 8.0
		float_speed = 2.5
		tilt_angle = 0.75
		tilt_speed = 0.75
		start_y = _control.position.y
		time_passed += randf_range(0.0, 10.0)
		_control.pivot_offset = _control.size / 2.0
		if self_obj is BaseButton and not Engine.is_editor_hint():
			(self_obj as BaseButton).mouse_entered.connect(SFX.play_hover)
	elif _node2d != null:
		# Node2D nodes
		start_y = _node2d.position.y


func _process(delta: float) -> void:
	time_passed += delta * float_speed
	var new_y := start_y + sin(time_passed) * float_distance
	if _control != null:
		_control.position.y = new_y
		_control.rotation_degrees = cos(time_passed * tilt_speed) * tilt_angle
	elif _node2d != null:
		_node2d.position.y = new_y
