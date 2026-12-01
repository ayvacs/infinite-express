extends Button

var float_distance: float = 8.0; # px
var float_speed: float = 2.5; # px
var tilt_angle: float = .75; # deg
var tilt_speed: float = .75; # deg

var start_y: float;
var time_passed: float = 0.0;

var offset: float = randf_range(0.0, 10.0);




# Called when the node enters the scene tree for the first time.
func _ready() -> void:
    start_y = position.y;
    time_passed += offset;
    pivot_offset = size / 2.0 # center pivot point
    mouse_entered.connect(SFX.play_hover)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
    time_passed += delta * float_speed;
    position.y = (start_y +
        sin(time_passed) * float_distance);
    rotation_degrees = (cos(time_passed * tilt_speed)
        * tilt_angle);


func _on_button_down() -> void:
    get_tree().quit();
