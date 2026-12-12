class_name DirectedJammer
extends PulsePart

var cfg: DirectedJammerData
var interrupted: int = 0
var _sweep: ColorRect


func _ready() -> void:
	super._ready()
	cfg = data as DirectedJammerData
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_sweep = ColorRect.new()
	_sweep.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://src/augments/active/directed_jammer/sweep.gdshader")
	_sweep.material = mat
	_sweep.hide()
	layer.add_child(_sweep)


func offline_reason() -> String:
	var why: String = super.offline_reason()
	if why == "" and body and cfg and body.power_j < cfg.energy_j:
		return "low reserve"
	return why


func in_cone(at: Vector3) -> bool:
	var cam: Camera3D = player.camera()
	var offset: Vector3 = at - cam.global_position
	return offset.length_squared() <= cfg.range_m * cfg.range_m and \
			offset.normalized().dot(-cam.global_basis.z) >= cos(deg_to_rad(cfg.cone_deg * 0.5))


func _on_start() -> void:
	super._on_start()
	body.power_j -= cfg.energy_j
	interrupted = 0
	Sfx.play_ui(&"ej4_pulse", -1.0, 0.03)
	rumble(0.65, 0.22, 0.19)
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = n as Enemy
		if e and e.alive and in_cone(e.body.chest_position()):
			e.interrupt_hardware(cfg.stun_time)
			interrupted += 1
			Fx._emit(&"sparks", e.body.chest_position(), Vector3.UP, Color(0.35, 0.84, 1.0), 6, 1.7)
		elif n is AttackDog:
			var dog: AttackDog = n as AttackDog
			if in_cone(dog.chest_position()):
				dog.disorient(cfg.stun_time)
				interrupted += 1
	# Only hostile electronics in the beam lose their programmed burst.
	for round_: Grenades.Round in Grenades.rounds():
		if round_.shooter is Enemy and round_.fuze_at > 0.0 and in_cone(round_.position):
			round_.fuze_at = -1.0
	for node: Node in get_tree().get_nodes_in_group(&"squads"):
		var sq: Squad = node as Squad
		if sq:
			sq.jam_until = maxf(sq.jam_until, sq.clock + cfg.jam_comms_s)


func _on_blend(amount: float) -> void:
	_sweep.visible = amount > 0.0
	(_sweep.material as ShaderMaterial).set_shader_parameter(&"progress", 1.0 - amount)
