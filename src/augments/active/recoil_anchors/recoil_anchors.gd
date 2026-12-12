class_name RecoilAnchors
extends ActivePart

var cfg: RecoilAnchorsData
var locked: bool = false


func _ready() -> void:
	super._ready()
	cfg = data as RecoilAnchorsData
	state_changed.connect(_on_state)


func can_start() -> bool:
	return super.can_start() and player != null and player.is_on_floor() and not player.is_dashing() \
			and not player.is_sprinting() and player.move_state == Player.MoveState.NORMAL


func _on_denied() -> void:
	Sfx.play_ui(&"kr5_denied", -6.0, 0.0)


func _on_start() -> void:
	Sfx.play_ui(&"ba2_clamp", -2.0, 0.02)
	player.anchors = self


func _on_state(next: State) -> void:
	if next != State.ACTIVE:
		return
	locked = true
	body.set_stat_scale(&"recoil", cfg.recoil_mul)
	body.set_stat_scale(&"damage_per_kj", cfg.armor_mul)
	player.spread_scale = cfg.spread_mul
	player.penetration_scale = cfg.pen_bonus
	player.creep_scale = cfg.creep_mul
	rumble(0.18, 0.62, 0.09)


func _physics_process(_delta: float) -> void:
	if is_running() and (not player.is_on_floor() or player.is_sprinting() or player.is_dashing() \
			or player.move_state != Player.MoveState.NORMAL):
		stop()


func _on_stop() -> void:
	player.anchors = null
	if not locked:
		return
	locked = false
	body.set_stat_scale(&"recoil", 1.0)
	body.set_stat_scale(&"damage_per_kj", 1.0)
	player.spread_scale = 1.0
	player.penetration_scale = 1.0
	player.creep_scale = 1.0
