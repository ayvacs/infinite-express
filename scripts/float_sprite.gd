extends Sprite2D

var float_distance: float = 4.0; # px
var float_speed: float = 1.5; # px

var start_y: float;
var time_passed: float = 0.0;




# Called when the node enters the scene tree for the first time.
func _ready() -> void:
    start_y = position.y;


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
    time_passed += delta * float_speed;
    position.y = (start_y +
        sin(time_passed) * float_distance);
        
