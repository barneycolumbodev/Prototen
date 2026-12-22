class_name DeathContext
extends RefCounted
## Everything one death knows (docs/design.md §5.11): who, where and how, and
## the things falls and finishers do over and over. Points are on the stage:
## the operative dies at the origin, his killer comes from +Z.

## How a fall leaves him: kneeling, on his back (both still posed, so a blade
## or a boot lands where it should), or limp.
enum Ends { KNEES, BACK, LIMP }

const CHEST: Vector3 = Vector3(0.0, 0.06, 0.12)
const THROAT: Vector3 = Vector3(0.0, 0.05, 0.07)
const FACE: Vector3 = Vector3(0.0, 0.1, 0.1)

var player: Player
var stage: CineStage
var cfg: DeathConfig
var a: Puppet
var coat: BloodCoat
var hurt: HurtInfo
## Who comes for him: an Enemy (`enemy`, played by `k`), a dog, a machine, or nobody.
var killer: Node3D
var enemy: Enemy
## He stays where he is and isn't posed (`k` is null): airborne, or on a machine gun.
var frozen: bool = false
var k: Puppet
var mate: Enemy
var m: Puppet
var ends: Ends = Ends.LIMP
## Can't be posed to the floor: in the air, sliding, off an edge, blown up.
var loose: bool = false
var velocity: Vector3 = Vector3.ZERO
var airborne: bool = false
var sliding: bool = false
var edge: bool = false
## Clear floor towards the killer and behind him (m).
var way_in: float = 4.0
var behind: float = 2.0
## When he's down, and where his hips are by then.
var down: float = 1.1
var spot: Vector3 = Vector3.ZERO
var arrive: float = 1.3
var no_head: bool = false
var _gun_node: Node3D
var _hidden: Array[MeshInstance3D] = []


# ------------------------------------------------------------------ asking

func is_auto() -> bool:
	return hurt.weapon != null and hurt.weapon.pellets <= 1 and (hurt.hits >= 3 or (enemy != null and enemy.config.fire_interval < 0.2))


func shotgun() -> bool:
	return hurt.weapon != null and hurt.weapon.pellets > 1


## &"hatchet" or &"cleaver" when that's what he carries, else &"".
func k_blade() -> StringName:
	return enemy.body.weapon_id if enemy and SnatchableWeapon.is_melee_id(enemy.body.weapon_id) else &""


## Where the round went in, by height: &"head", &"neck", &"chest", &"belly" or &"legs".
func zone() -> StringName:
	var top: float = player.camera().global_position.y - player.global_position.y
	var y: float = (hurt.point.y - player.global_position.y) / maxf(top, 0.4)
	if y > 0.93:
		return &"head"
	if y > 0.86:
		return &"neck"
	if y > 0.64:
		return &"chest"
	return &"belly" if y > 0.45 else &"legs"


## The way the blow travels, flat, on the stage.
func blow() -> Vector3:
	return Vector3(0.0, 0.0, -1.0)


func world(p: Vector3) -> Vector3:
	return stage.xf * p


func local(p: Vector3) -> Vector3:
	return stage.xf.affine_inverse() * p


## `p` on the floor under it.
func ground(p: Vector3) -> Vector3:
	var y: float = stage.floor_under(world(Vector3(p.x, 0.0, p.z)))
	return Vector3(p.x, clampf(y - stage.xf.origin.y, -0.6, 0.6) if is_finite(y) else 0.0, p.z)


func chest() -> CineRef:
	return a.ref(&"chest", CHEST)


func head() -> CineRef:
	return a.ref(&"head", Vector3(0.0, 0.1, 0.04))


# ------------------------------------------------------------------ people

## Steps `who` from `from` to `to` (stage) in `n` steps, boots planted
## between them, his hips riding along.
func reel(who: Puppet, t0: float, t1: float, from: Vector3, to: Vector3, n: int, yaw: float = 0.0, lift: float = 0.09) -> void:
	var face: Basis = Basis(Vector3.UP, deg_to_rad(yaw))
	var way: Vector3 = to - from
	var dt: float = (t1 - t0) / n
	who.track.key(t0, {&"foot_l": CineRef.at(ground(from + face * Vector3(0.15, 0.0, 0.06))),
			&"foot_r": CineRef.at(ground(from + face * Vector3(-0.15, 0.0, -0.06)))}, &"cut")
	who.track.move(t0, t1, {&"root": to}, &"out")
	for i: int in n:
		var right: bool = i % 2 == 0
		var over: float = 0.6 if i < n - 1 else 0.0
		var at: Vector3 = from + way * ((i + 1.0 + over * 0.5) / n) + face * Vector3(-0.17 if right else 0.17, 0.0, 0.0)
		who.track.step(t0 + dt * i, t0 + dt * (i + 0.95), &"foot_r" if right else &"foot_l", CineRef.at(ground(at)), lift)


## `who` (still on his own clips) comes to `to` by `at_time`: from where he
## stands if that's near and open, else from just outside the picture. Then
## the scene has him.
func bring(who: Puppet, to: Vector3, at_time: float, aiming: bool = true) -> void:
	var e: Enemy = who.enemy
	who.asleep = true
	var here: Vector3 = local(e.global_position)
	var from: Vector3 = Vector3(here.x, 0.0, here.z)
	var leave: float = 0.1
	var gap: float = from.distance_to(to)
	var near: bool = absf(here.y) < 0.6 and gap <= cfg.near_range and gap / (at_time - leave) <= cfg.run_speed * 1.25 \
			and _open(e.global_position, world(to))
	if not near:
		leave = 0.45
		from = to + Vector3(0.0, 0.0, clampf((at_time - leave) * cfg.run_speed * 0.85, 0.5, maxf(way_in - to.z, 0.5)))
	var last: Array[Vector3] = [from]
	stage.during(leave, at_time, func(w: float, delta: float) -> void:
		if not who.asleep or not is_instance_valid(e) or not e.alive:
			return
		var p: Vector3 = from.lerp(to, 1.0 - pow(1.0 - w, 1.5))
		var step: Vector3 = p - last[0]
		last[0] = p
		var at: Vector3 = world(p)
		var y: float = stage.floor_under(at + Vector3.UP * 0.3)
		at.y = y if is_finite(y) else at.y
		e.global_position = at
		var look: Vector3 = local(a.point(&"chest")) - p
		var yaw: float = stage.yaw + atan2(look.x, look.z)
		e.face(yaw)
		var v: Vector3 = Basis(Vector3.UP, -yaw) * (stage.xf.basis * step) / maxf(delta, 0.001)
		var fast: bool = v.length() > 2.6
		e.body.set_stance(&"run" if fast else &"loco")
		e.body.set_motion(v)
		if aiming and not fast:
			e.body.set_aim(0.0, -0.25, 1.0))
	stage.at(at_time, func() -> void:
		if is_instance_valid(e) and e.alive:
			who.wake(stage))


## `enemy` stays where he is with his gun on the body.
func watch() -> void:
	if frozen or enemy == null:
		return
	stage.during(0.05, 30.0, func(_w: float, _d: float) -> void:
		if not is_instance_valid(enemy) or not enemy.alive or not k.asleep:
			return
		var to: Vector3 = a.point(&"chest") - (enemy.global_position + Vector3.UP * 1.4)
		enemy.face(atan2(to.x, to.z))
		enemy.body.set_stance(&"loco")
		enemy.body.set_motion(Vector3.ZERO)
		enemy.body.set_aim(0.0, atan2(to.y, Vector2(to.x, to.z).length()), 1.0))


func _open(from: Vector3, to: Vector3) -> bool:
	return stage.ray(from + Vector3.UP * 0.9, to + Vector3.UP * 0.9).is_empty() and stage.ray(from + Vector3.UP * 0.35, to + Vector3.UP * 0.35).is_empty()


# ------------------------------------------------------------------ hurting him

func soak(more: float) -> void:
	coat.soak(minf(coat.amount + more, cfg.soak), stage.xf.origin)


## A hole in him: blood both ways, the jerk or, limp, the shove.
func hole(bone: StringName, offset: Vector3, along: Vector3, strength: float = 1.0) -> void:
	var at: Vector3 = a.point(bone, offset)
	var d: Vector3 = along.normalized()
	Gore.spray(at + d * 0.08, (d + Vector3.UP * 0.15).normalized(), 1.0 + 0.5 * strength, roundi(13.0 * strength))
	Gore.spray(at, (Vector3.UP * 0.35 - d).normalized(), 0.7 * strength, roundi(7.0 * strength))
	Gore.mist(at, d, 0.7 * strength)
	stage.sound(&"impact_flesh", at, 1.0, 0.12)
	soak(0.05 * strength)
	if a.limp:
		a.fall.push(bone, (d + Vector3.UP * 0.12) * 16.0 * strength, at)
	else:
		a.hit(d, strength, 0.7)
		a.jolt(&"chest", Vector3(0.0, randf_range(-90.0, 90.0) * strength, randf_range(-40.0, 40.0) * strength))


## His killer's own gun from where he stands (he isn't posed yet): real rounds
## that go by and hit what's behind.
func volley(e: Enemy, times: Array[float], bone: StringName = &"chest") -> void:
	for t0: float in times:
		stage.at(t0, func() -> void:
			var from: Vector3 = stage.xf * Vector3(0.0, 1.3, 4.0)
			if is_instance_valid(e) and e.alive and e.config.weapon and e.body.gun:
				from = e.body.muzzle_transform().origin
				e._rounds_this_engagement |= 1  # no tracer: it would go through the camera
				e._fire_at(a.point(bone), 0.5)
			var off: Vector3 = Vector3(randf_range(-0.13, 0.13), randf_range(-0.12, 0.14), 0.1)
			hole(bone, off, a.point(bone) - from, randf_range(0.6, 1.0)))


## A round from the gun in `who`'s hands into `bone`.
func shoot(who: Puppet, bone: StringName = &"chest", strength: float = 1.0, kick: float = 1.0) -> void:
	if who == null or who.held == null or who.asleep or who.limp or not who.enemy.alive:
		return
	stage.fire(who, kick)
	var gun: Transform3D = who.held_transform()
	var w: WeaponData = who.enemy.config.weapon
	if w.pellets <= 1 and w.weapon_class != WeaponData.WeaponClass.HANDGUN:
		Fx.eject_shell(gun * Vector3(0.03, 0.06, 0.02), gun.basis * Vector3(-0.4, 1.4, 2.0), gun.basis)
	var from: Vector3 = who.muzzle()
	var at: Vector3 = a.point(bone, Vector3(randf_range(-0.1, 0.1), randf_range(-0.08, 0.12), 0.08))
	var d: Vector3 = (at - from).normalized()
	hole(bone, Vector3(randf_range(-0.1, 0.1), randf_range(-0.05, 0.1), 0.08), d, strength)
	var h: Dictionary = stage.ray(from + d * 0.3, from + d * 7.0)
	if not h.is_empty():
		var p: Vector3 = h[&"position"]
		var n: Vector3 = h[&"normal"]
		Gore.splat(p, n, randf_range(0.18, 0.42), d)
		if Fx.enabled:
			Fx._emit(&"dust", p, (n - d * 0.4).normalized(), Color(0.5, 0.47, 0.43, 0.6), 7, 0.7)


## A blade going into `bone`: a deep cut, the blood off the edge along `along`.
func cut(bone: StringName, offset: Vector3, along: Vector3, strength: float = 1.0) -> void:
	var at: Vector3 = a.point(bone, offset)
	var d: Vector3 = along.normalized()
	Gore.spray(at, (Vector3.UP * 0.7 - d * 0.6).normalized(), 1.4 * strength, roundi(26.0 * strength))
	Gore.spray(at, (d + Vector3.UP * 0.2).normalized(), 1.1 * strength, roundi(14.0 * strength))
	Gore.mist(at, Vector3.UP, strength)
	soak(0.14 * strength)
	if a.limp:
		a.fall.push(bone, d * 20.0 * strength, at)
	else:
		a.hit(d, 1.1 * strength, 0.8)


# ------------------------------------------------------------------ his things

## His gun leaves his hands and falls where it falls.
func drop_gun(t: float, v: Vector3) -> void:
	stage.at(t, func() -> void:
		if a.held == null or a.held.node == null:
			return
		var node: Node3D = a.held.node
		var body: RigidBody3D = RigidBody3D.new()
		body.collision_layer = Ballistics.LAYER_DEBRIS
		body.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
		body.mass = 3.5
		var box: AABB = AABB()
		var inv: Transform3D = node.global_transform.affine_inverse()
		for n: Node in node.find_children("*", "MeshInstance3D", true, false):
			var src: MeshInstance3D = n as MeshInstance3D
			if not src.is_visible_in_tree() or src.mesh == null:
				continue
			var copy: MeshInstance3D = MeshInstance3D.new()
			copy.mesh = src.mesh
			copy.skin = null
			copy.material_override = src.material_override
			for s: int in src.get_surface_override_material_count():
				copy.set_surface_override_material(s, src.get_surface_override_material(s))
			copy.transform = inv * src.global_transform
			body.add_child(copy)
			var part: AABB = copy.transform * src.mesh.get_aabb()
			box = box.merge(part) if box.has_volume() else part
		if not box.has_volume():
			body.free()
			return
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = box.size.max(Vector3.ONE * 0.05)
		cs.shape = shape
		cs.position = box.get_center()
		body.add_child(cs)
		var at: Transform3D = a.held_transform()
		stage.prop(body)
		body.global_transform = at
		body.linear_velocity = stage.xf.basis * v
		body.angular_velocity = Vector3(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0), randf_range(-5.0, 5.0))
		node.visible = false
		_gun_node = node
		a.held = null)


## His finger's still on the trigger: `times` are when it goes off.
func wild(times: Array[float]) -> void:
	if a.held == null or a.held.node == null or player.weapon().data == null or randf() > cfg.wild_shots:
		return
	for t0: float in times:
		stage.at(t0, func() -> void:
			if a.held and not a.limp:
				stage.fire(a, 1.0))


## His head leaves in one piece, helmet and all.
func behead(v: Vector3) -> void:
	var look: BodyAppearance = player.operative.appearance
	var helm: MeshInstance3D = look.part_mesh("operative_helmet")
	if no_head or helm == null or not helm.visible:
		return
	no_head = true
	var at: Transform3D = Transform3D(a.skeleton.global_basis * a.skeleton.get_bone_global_pose(a.skeleton.find_bone(&"head")).basis
			* a.skeleton.get_bone_global_rest(a.skeleton.find_bone(&"head")).basis.inverse(), a.point(&"head", Vector3(0.0, 0.1, 0.02)))
	for part: String in ["operative_helmet", "operative_head"]:
		var mi: MeshInstance3D = look.part_mesh(part)
		if mi and mi.visible:
			mi.visible = false
			_hidden.append(mi)
	Gore.throw_gib(_centred(helm.mesh), at, v, Vector3(randf_range(-9.0, 9.0), randf_range(-4.0, 4.0), randf_range(-9.0, 9.0)), 0.16,
			helm.get_active_material(0))
	stage.forget_head(a)
	stage.sound(&"gore_sever", at.origin, 2.0)
	Gore.spray(at.origin, Vector3.UP, 1.6, 40)
	Gore.mist(at.origin, Vector3.UP, 1.4)
	soak(0.3)


## `mesh` (in the skeleton's rest space) round its own middle.
static func _centred(mesh: Mesh) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	var out: ArrayMesh = ArrayMesh.new()
	var shift: Transform3D = Transform3D(Basis(), -mesh.get_aabb().get_center())
	for i: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(i)
		arrays[Mesh.ARRAY_BONES] = null
		arrays[Mesh.ARRAY_WEIGHTS] = null
		var bare: ArrayMesh = ArrayMesh.new()
		bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		st.clear()
		st.append_from(bare, 0, shift)
		st.commit(out)
	return out


## Everything of his back where it was.
func restore() -> void:
	if is_instance_valid(_gun_node):
		_gun_node.visible = true
	for mi: MeshInstance3D in _hidden:
		if is_instance_valid(mi):
			mi.visible = true
	_hidden.clear()
	if coat:
		coat.clear()
	if a:
		if a.fall:
			a.fall.remove()
			a.fall = null
		if is_instance_valid(a.skeleton):
			a.skeleton.reset_bone_poses()
