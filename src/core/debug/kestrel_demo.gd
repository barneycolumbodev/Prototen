extends Node
## Test room -- --demo=kestrel. A fixed-physics take for checking the
## transition, panning, return to zero, hip kick and magazine change.

var room: TestRoom
var _tick: int = 0


func _ready() -> void:
	DebugOverlay.visible = false
	Settings.adaptive.held = true
	var p := room.player
	p.invulnerable = true
	p.global_position = Vector3(0.0, 0.0, 10.0)
	p.set_view(0.0, deg_to_rad(-2.0))
	p.reset_camera_smoothing()
	p.weapon().select_now(p.weapon().index_of("AMR-50 Kestrel"))


func _physics_process(_delta: float) -> void:
	_tick += 1
	var p := room.player
	var w := p.weapon()
	if _tick >= 30 and _tick < 108:
		var to := p.camera().global_position.direction_to(room.shooting_range.target_point(0))
		var yaw := atan2(-to.x, -to.z) + 0.048 * (1.0 - smoothstep(66, 97, _tick))
		p.set_view(lerp_angle(p.yaw, yaw, 0.14), lerpf(p.pitch, asin(to.y), 0.14))
	w.script_input(_tick == 110 or _tick == 198, _tick >= 42 and _tick < 150, _tick == 239)
	if _tick >= 433:
		get_tree().quit()
