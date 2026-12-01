class_name StuffedShell
extends Node3D
## An M32 shell fired into a man's back in the Clinch (X, docs/design.md
## §5.7c, owner 2026-11-29: "fire a grenade into them and then kick them
## forward"): point-blank, armed by hand, so the 9 m minimum doesn't apply. It
## beeps and blinks in him and bursts `fuse` s later (world time: RX-9 slows
## it), or the moment he hits something after the kick. A human mortar. The burst is the round's own
## (Explosion.grenade: blast, fragments, fireball).

const SCENE_PATH: String = "res://assets/weapons/m32/grenade_40mm.gltf"

## Shells burst since start, and how many of them on a landing (tests, demos).
static var bursts: int = 0
static var landing_bursts: int = 0

var victim: Enemy
var grenade: GrenadeData
var weapon: WeaponData
var shooter: Node
var fuse: float = 1.2
var beep_every: float = 0.22
var burst_done: bool = false

var _left: float = 0.0
var _beep: float = 0.0
var _airborne: bool = false
var _light: OmniLight3D
var _dot: MeshInstance3D
var _dot_mat: StandardMaterial3D


## Puts a live shell on `e`'s chest (in his back with `in_back`: the Clinch's
## X fires it in there). Returns it.
static func attach(e: Enemy, g: GrenadeData, w: WeaponData, by: Node, p_fuse: float, p_beep: float, in_back: bool = false) -> StuffedShell:
	var s: StuffedShell = StuffedShell.new()
	s.name = "StuffedShell"
	s.victim = e
	s.grenade = g
	s.weapon = w
	s.shooter = by
	s.fuse = p_fuse
	s.beep_every = p_beep
	var socket: Node3D = e.body.bone_attachment(&"chest") if e.body else e
	socket.add_child(s)
	s.position = Vector3(0.0, 0.05, -0.15 if in_back else 0.16)
	return s


func _ready() -> void:
	_left = fuse
	if ResourceLoader.exists(SCENE_PATH):
		var scene: PackedScene = load(SCENE_PATH) as PackedScene
		if scene:
			var round_node: Node3D = scene.instantiate() as Node3D
			add_child(round_node)
			round_node.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			for n: Node in round_node.find_children("*", "GeometryInstance3D", true, false):
				(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dot_mat = StandardMaterial3D.new()
	_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dot_mat.albedo_color = Color(1.0, 0.12, 0.08)
	_dot_mat.emission_enabled = true
	_dot_mat.emission = Color(1.0, 0.1, 0.05)
	_dot_mat.emission_energy_multiplier = 4.0
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.012
	sphere.height = 0.024
	sphere.radial_segments = 8
	sphere.rings = 4
	_dot = MeshInstance3D.new()
	_dot.mesh = sphere
	_dot.material_override = _dot_mat
	_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dot.position = Vector3(0.0, 0.03, 0.03)
	add_child(_dot)
	if Fx.enabled:
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.15, 0.08)
		_light.light_energy = 0.0
		_light.omni_range = 1.6
		_light.shadow_enabled = false
		add_child(_light)
	if victim:
		victim.launch_landed.connect(_on_landed)


func _physics_process(delta: float) -> void:
	if burst_done:
		return
	_left -= delta
	_beep -= delta
	if _beep <= 0.0:
		# Faster as it runs down.
		_beep = beep_every * clampf(_left / maxf(fuse, 0.01), 0.35, 1.0)
		Sfx.play_at(&"clinch_beep", global_position, -4.0, 0.0)
		_dot.visible = true
		if _light:
			_light.light_energy = 1.6
	else:
		_dot.visible = _beep > beep_every * 0.5
		if _light:
			_light.light_energy = move_toward(_light.light_energy, 0.0, delta * 12.0)
	if victim and is_instance_valid(victim) and (victim.in_air() or victim.is_hurled()):
		_airborne = true
	if _left <= 0.0:
		_burst()


func _on_landed(_e: Enemy) -> void:
	if _airborne and not burst_done:
		landing_bursts += 1
		_burst()


func _burst() -> void:
	if burst_done:
		return
	burst_done = true
	bursts += 1
	var at: Vector3 = global_position
	var world: Node3D = get_tree().current_scene as Node3D
	if victim and is_instance_valid(victim) and victim.get_parent() is Node3D:
		world = victim.get_parent() as Node3D
	if world == null:
		world = get_parent() as Node3D
	if victim and is_instance_valid(victim) and victim.alive:
		# He's at the centre of it: nothing of him survives.
		victim.health = 0.0
	Explosion.grenade(world, at, Vector3.UP, grenade, weapon, shooter if is_instance_valid(shooter) else null, false)
	if victim and is_instance_valid(victim):
		if victim.alive:
			victim.die(null, &"chest", &"impact")
		victim.burst(Vector3.UP * 4.0)
		EventBus.clinch_kill.emit(victim, &"stuffed_shell")
	queue_free()
