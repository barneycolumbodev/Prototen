class_name BreachDoor
extends Node3D
## One doorway on Deep Water (docs/design.md §7.4), hung from a "door" marker
## of the layout: one leaf or two, wood, steel or glass.
##
## Shut, it's a wall to eyes and people and a board to bullets. It swings both
## ways, always away from whoever opens it, so nobody is ever shut in by it.
## Eased open (`ease_open`) it makes almost no noise and swings shut again;
## kicked (`kick`) it slams round and stays that way, or comes off its hinges,
## and everyone behind it is thrown back. A moving or open leaf lets people
## pass (men walk by the navigation mesh, which doesn't know where the leaf
## is), but still stops what a board stops.

enum State { SHUT, OPENING, OPEN, SHUTTING, SLAMMING, GONE }

const THICK: float = 0.05

var cfg: BreachConfig
var width: float = 1.5
var height: float = 2.4
var style: String = "plank"
var building: String = ""
## A point inside the room the door belongs to (Godot space).
var into: Vector3
## Unit vectors: along the wall, and through the door (its front).
var along: Vector3
var through: Vector3
var state: State = State.SHUT
## Which way it's swinging: +1 toward `through`.
var side: float = 1.0
## 0 shut .. 1 as far as it goes, and what that is in degrees.
var swing: float = 0.0
var reach_deg: float = 88.0
## Kicked: the lock is gone, it never shuts again.
var busted: bool = false
var wear: float = 0.0
var leaves: Array[Leaf] = []
var kicks: int = 0
var _time: float = 0.0
var _swing_time: float = 0.4
var _idle: float = 0.0
var _dogs: float = 0.0


class Leaf:
	extends AnimatableBody3D
	var door: BreachDoor
	## Which end of the opening it hangs from (local x sign), its width.
	var hinge: float = 1.0
	var span: float = 1.0
	var mesh: MeshInstance3D
	var glass: MeshInstance3D
	var glass_shape: CollisionShape3D

	func on_ballistic_hit(hit: BallisticHit) -> void:
		door.on_shot(self, hit)


static func make(m: Dictionary, p_cfg: BreachConfig) -> BreachDoor:
	var d: BreachDoor = BreachDoor.new()
	d.cfg = p_cfg
	d.width = ChinatownMap.fnum(m, "w", 1.5)
	d.height = ChinatownMap.fnum(m, "h", 2.4)
	d.style = ChinatownMap.fstr(m, "style")
	d.building = ChinatownMap.fstr(m, "building")
	d.into = ChinatownMap.fpos(m, "into")
	d.basis = Basis(Vector3.UP, deg_to_rad(ChinatownMap.fnum(m, "yaw")))
	d.position = ChinatownMap.fpos(m)
	d.along = d.basis.x
	d.through = d.basis.z
	var lit: Array = m.get("lit", [[0.5, 0.5, 0.5], [0.25, 0.25, 0.25]])
	var lit_front: Array = lit[0]
	var lit_back: Array = lit[1]
	var front: Vector3 = _light(lit_front)
	var back: Vector3 = _light(lit_back)
	var hinge: float = ChinatownMap.fnum(m, "hinge", 1.0)
	if ChinatownMap.fbool(m, "double"):
		d._hang(-1.0, d.width * 0.5, front, back)
		d._hang(1.0, d.width * 0.5, front, back)
	else:
		d._hang(signf(hinge), d.width, front, back)
	d._place()
	return d


static func _light(a: Array) -> Vector3:
	var r: float = a[0]
	var g: float = a[1]
	var b: float = a[2]
	return Vector3(r, g, b)


func _ready() -> void:
	set_physics_process(false)


func _hang(hinge: float, span: float, front: Vector3, back: Vector3) -> void:
	var leaf: Leaf = Leaf.new()
	leaf.name = "Leaf%d" % leaves.size()
	leaf.door = self
	leaf.hinge = hinge
	leaf.span = span
	leaf.sync_to_physics = false
	leaf.collision_layer = Ballistics.LAYER_WORLD
	leaf.collision_mask = 0
	leaf.set_meta(&"surface", &"thin_metal" if style in ["steel", "bolted"] else &"wood")
	SmoothMotion.on(leaf)
	var glazed: bool = style == "french"
	var low: float = 0.72 if glazed else height
	# The two leaves of a pair lap 1 cm where they meet: no sight line down the middle.
	var lap: float = 0.01 if span < width else 0.0
	leaf.add_child(_box_shape(Vector3(span + lap, low, THICK), Vector3(-hinge * lap * 0.5, (low - height) * 0.5, 0.0)))
	if glazed:
		leaf.glass_shape = _box_shape(Vector3(span + lap, height - low, THICK), Vector3(-hinge * lap * 0.5, low * 0.5, 0.0))
		leaf.add_child(leaf.glass_shape)
	leaf.mesh = MeshInstance3D.new()
	leaf.mesh.mesh = DoorMesh.leaf(style, span, height, hinge)
	leaf.mesh.material_override = DoorMesh.material()
	leaf.mesh.layers = ChinatownMap.MAP_LAYER
	leaf.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.mesh.visibility_range_end = 75.0
	leaf.mesh.set_instance_shader_parameter(&"lit_front", front)
	leaf.mesh.set_instance_shader_parameter(&"lit_back", back)
	leaf.add_child(leaf.mesh)
	if glazed:
		leaf.glass = MeshInstance3D.new()
		var pane: BoxMesh = BoxMesh.new()
		pane.size = Vector3(span - 0.2, height - low - 0.2, 0.012)
		leaf.glass.mesh = pane
		leaf.glass.position = Vector3(0.0, low * 0.5 - 0.02, 0.0)
		leaf.glass.material_override = DoorMesh.glass()
		leaf.glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.glass.visibility_range_end = 60.0
		leaf.add_child(leaf.glass)
	add_child(leaf)
	leaves.append(leaf)


static func _box_shape(size: Vector3, at: Vector3) -> CollisionShape3D:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = at
	return cs


# ------------------------------------------------------------------ where things are

func centre() -> Vector3:
	return position + Vector3.UP * height * 0.5


## Which side of the door `p` is on: +1 in front (the way `through` points).
func side_of(p: Vector3) -> float:
	return 1.0 if (p - position).dot(through) >= 0.0 else -1.0


## `p` as (metres along the wall from the middle, height over the sill, metres through).
func local(p: Vector3) -> Vector3:
	var v: Vector3 = p - position
	return Vector3(v.dot(along), v.y, v.dot(through))


func is_shut() -> bool:
	return state == State.SHUT or (state in [State.OPENING, State.SHUTTING] and swing < 0.12)


## Does it hide whoever is behind it?
func hides() -> bool:
	return state == State.SHUT


# ------------------------------------------------------------------ opening

## Swings open quietly, away from `from`. `seconds`: how fast.
func ease_open(from: Vector3, seconds: float) -> void:
	_idle = 0.0
	if state in [State.OPENING, State.OPEN, State.SLAMMING, State.GONE]:
		return
	if state == State.SHUT:
		side = -side_of(from)
		Sfx.play_at(&"door_open", centre(), -9.0 if seconds < 0.5 else -15.0, 0.06)
	_go(State.OPENING, seconds, cfg.open_deg)


## Slams it open away from `from`. `power`: 1 is a stock operative's boot.
## `by` is thrown credit for whoever is behind it. Returns how many it hit.
func kick(from: Vector3, power: float, by: Node) -> int:
	if state in [State.SLAMMING, State.GONE] or (state == State.OPEN and busted):
		return 0
	kicks += 1
	side = -side_of(from)
	busted = true
	wear += power / maxf(cfg.hinges, 0.1)
	var push: Vector3 = through * side
	var hit: int = _throw_back(push, power, by)
	_splinter(push, power)
	Sfx.play_at(&"door_kick", centre(), 3.0, 0.05)
	if wear >= 1.0:
		_come_off(push, power)
	else:
		_go(State.SLAMMING, cfg.slam_time, cfg.slam_deg)
	_alarm(by)
	return hit


## Torn off by a blast, a machine, or enough lead.
func blow(push: Vector3, power: float, by: Node) -> void:
	if state == State.GONE:
		return
	side = 1.0 if push.dot(through) >= 0.0 else -1.0
	busted = true
	_throw_back(through * side, power * 0.8, by)
	_splinter(through * side, power)
	Sfx.play_at(&"door_kick", centre(), 2.0, 0.08)
	_come_off(through * side, power)


func on_shot(leaf: Leaf, hit: BallisticHit) -> void:
	if leaf.glass and leaf.glass.visible and hit.point.y > position.y + 0.72:
		_break_glass(leaf, hit.direction)
	if hit.damage == null:
		return
	wear += hit.damage.amount / maxf(cfg.wear_limit, 1.0)
	if wear < 1.0 or state == State.GONE:
		return
	blow(hit.direction, 0.8, hit.shooter)


func _break_glass(leaf: Leaf, dir: Vector3) -> void:
	leaf.glass.visible = false
	leaf.glass_shape.set_deferred(&"disabled", true)
	var at: Vector3 = leaf.glass.global_position
	Sfx.play_at(&"glass_shatter", at, -2.0, 0.08)
	if Fx.enabled:
		Fx.debris(at, dir.normalized() * 2.0, Color(0.75, 0.85, 0.86), 0.05, 5, 5.0, &"glass")
		Fx._emit(&"glass", at, dir, Color(0.85, 0.95, 1.0, 1.0), 14, 1.0)


func _go(to: State, seconds: float, degrees: float) -> void:
	state = to
	_swing_time = maxf(seconds, 0.02)
	reach_deg = degrees
	_time = 0.0
	_idle = 0.0
	# People pass a leaf that isn't shut; rounds still meet it.
	for leaf: Leaf in leaves:
		leaf.collision_layer = Ballistics.LAYER_DEBRIS
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_time += delta
	match state:
		State.OPENING:
			swing = minf(swing + delta / _swing_time, 1.0)
			if swing >= 1.0:
				state = State.OPEN
				_time = 0.0
		State.SLAMMING:
			swing = minf(swing + delta / _swing_time, 1.0)
			if swing >= 1.0 and _time > _swing_time + 0.5:
				state = State.OPEN
				set_physics_process(false)
		State.OPEN:
			_idle += delta
			if busted:
				set_physics_process(false)
			elif _idle >= cfg.shut_after:
				state = State.SHUTTING
				_swing_time = cfg.shut_time
		State.SHUTTING:
			swing = maxf(swing - delta / _swing_time, 0.0)
			if swing <= 0.0:
				state = State.SHUT
				for leaf: Leaf in leaves:
					leaf.collision_layer = Ballistics.LAYER_WORLD
				Sfx.play_at(&"door_shut", centre(), -12.0, 0.06)
				set_physics_process(false)
		_:
			set_physics_process(false)
			return
	_place()


func _place() -> void:
	var a: float = swing * swing * (3.0 - 2.0 * swing)
	if state == State.SLAMMING:
		# It arrives at once, then shudders on the stop.
		a = 1.0 - pow(1.0 - swing, 2.0)
		var t: float = _time - _swing_time
		if t > 0.0:
			a -= 0.09 * exp(-t * 9.0) * absf(sin(t * 26.0))
	var turn: float = deg_to_rad(reach_deg) * a * side
	for leaf: Leaf in leaves:
		if leaf.get_parent() != self:
			continue
		var b: Basis = Basis(Vector3.UP, turn * leaf.hinge)
		var post: Vector3 = Vector3(leaf.hinge * width * 0.5, height * 0.5, 0.0)
		leaf.transform = Transform3D(b, post + b * Vector3(-leaf.hinge * leaf.span * 0.5, 0.0, 0.0))


# ------------------------------------------------------------------ what a kicked door does

## Men and dogs on the far side: straight behind it they fly, against the
## wall beside it they stagger.
func _throw_back(push: Vector3, power: float, by: Node) -> int:
	var hits: int = 0
	var theirs: bool = by is Enemy or by is AttackDog or (by is HunterKiller and not (by as HunterKiller).hacked)
	for n: Node in Enemy.in_reach(get_tree()):
		var e: Enemy = n as Enemy
		var dog: AttackDog = n as AttackDog
		if n == by or (e == null and dog == null) or (e and not e.alive) or (dog and not dog.alive):
			continue
		# They don't knock their own down.
		if theirs:
			continue
		var l: Vector3 = local((n as Node3D).global_position)
		var deep: float = l.z * side
		if deep < -0.15 or deep > cfg.throw_depth or absf(l.y) > 1.6:
			continue
		var off: float = absf(l.x) - width * 0.5
		if off < 0.45:
			var v: Vector3 = (push * cfg.throw_speed + along * l.x * 0.9) * clampf(power, 0.75, 1.5) + Vector3.UP * cfg.throw_up
			if dog:
				dog.strike(cfg.throw_damage * power, push * cfg.throw_speed, by)
			elif e.boss:
				e.knock_back(push * 2.0, by, cfg.throw_damage * power, 0.0)
			else:
				e.launch(v, by, cfg.morale_loss, 17.0, cfg.throw_tumble, cfg.throw_stun, cfg.throw_damage * power, 12.0, 30.0)
			hits += 1
		elif off < cfg.side_reach and deep < 1.7:
			if e and not e.boss:
				e.knock_back(push * cfg.side_push * 0.5 + along * signf(l.x) * cfg.side_push + Vector3.UP * 0.6, by, 0.0, cfg.morale_loss * 0.6)
				hits += 1
	# They come through it at you: a shove, and no more than that.
	if theirs:
		var you: Player = get_tree().get_first_node_in_group(&"player") as Player
		if you and not you.dead:
			var l: Vector3 = local(you.global_position)
			if l.z * side > -0.1 and l.z * side < 1.5 and absf(l.x) < width * 0.5 + 0.3 and absf(l.y) < 1.6:
				you.velocity += push * cfg.men_shove + Vector3.UP * 1.2
				you.take_damage(cfg.men_damage, -push)
				you.kick_view(Vector3(3.2, 0.0, 2.0))
				hits += 1
	return hits


func _splinter(push: Vector3, power: float) -> void:
	if not Fx.enabled:
		return
	var metal: bool = style in ["steel", "bolted"]
	var lock: Vector3 = position + Vector3.UP * 1.05 - along * (leaves[0].hinge * width * 0.42 if leaves.size() == 1 else 0.0) + push * 0.1
	if metal:
		Fx._emit(&"sparks", lock, push, Color(1.0, 0.8, 0.45), 18, 1.2)
	else:
		Fx.debris(lock, push * 5.0 * power + Vector3.UP * 1.2, Color(0.34, 0.2, 0.11), 0.075, 7, 3.0, &"wood")
		Fx._emit(&"splinters", lock, push, Color(0.62, 0.42, 0.24), 26, 1.7)
	Fx._emit(&"dust", centre() + push * 0.2, push, Color(0.8, 0.77, 0.7, 0.5), 16, 1.1)
	for leaf: Leaf in leaves:
		if leaf.glass and leaf.glass.visible:
			_break_glass(leaf, push)


## Off its hinges: each leaf becomes a loose board, flat on its way out.
func _come_off(push: Vector3, power: float) -> void:
	state = State.GONE
	set_physics_process(false)
	for leaf: Leaf in leaves:
		var body: RigidBody3D = RigidBody3D.new()
		body.name = "LooseDoor"
		body.mass = 34.0
		body.collision_layer = Ballistics.LAYER_DEBRIS
		body.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
		body.set_meta(&"surface", leaf.get_meta(&"surface"))
		body.add_child(_box_shape(Vector3(leaf.span, height, THICK), Vector3.ZERO))
		SmoothMotion.on(body)
		var at: Transform3D = leaf.global_transform
		leaf.remove_child(leaf.mesh)
		body.add_child(leaf.mesh)
		leaf.collision_layer = 0
		leaf.queue_free()
		add_child(body)
		body.global_transform = Transform3D(at.basis, at.origin + push * 0.12)
		body.reset_physics_interpolation()
		body.linear_velocity = push * cfg.fly_speed * clampf(power, 0.7, 1.5) + Vector3.UP * 1.6
		# The kick is low: the top falls away over it.
		body.angular_velocity = Vector3.UP.cross(push) * randf_range(1.2, 2.6) + Vector3.UP * randf_range(-1.4, 1.4)
		var rest: Tween = body.create_tween()
		rest.tween_interval(cfg.fly_time)
		rest.tween_callback(func() -> void:
			body.freeze = true
			body.collision_mask = 0)
	leaves.clear()


## Everyone near hears a door go.
func _alarm(by: Node) -> void:
	if not (by is Player):
		return
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = n as Enemy
		if e == null or not e.alive or e.passive or e.global_position.distance_to(position) > cfg.noise:
			continue
		e.last_known = position
		e.awareness = maxf(e.awareness, 0.85)
		if e.state == Enemy.State.IDLE:
			e._enter(Enemy.State.ALERT)
