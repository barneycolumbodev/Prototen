extends Node3D
## Blood and gore (docs/design.md §5.5). Autoloaded as Gore.
##
## Blood is simulated as drops, not drawn as clouds (owner, 2026-11-11: "the
## blood is very simple and not simulated accurately, rather obnoxious light
## red clouds"):
## - In the air: BloodDrops. Every drop flies on its own path under gravity
##   and air drag (small drops stop and sink within half a metre, heavy ones
##   arc away), lit by the scene, one draw call for all of them. What leaves
##   a wound: fine back-spatter toward the shooter from the entry, a cone
##   along the round from the exit, a gout that carries to the wall behind;
##   a stump pumps a stream in beats (Enemy.Bleeder → spurt()); flying
##   pieces trail drops.
## - On surfaces: stains where the drops actually come down (they are traced
##   against the level when launched). A drop that lands square leaves a
##   round stain, one that lands at an angle a long one with its tail
##   pointing the way it was going (width ÷ length = the sine of the impact
##   angle, as in real bloodstain patterns); big ones on a wall run down it.
##   Stains start red and wet and dry dark. One MultiMesh: MAX_SPLATS big
##   stains and MAX_SPOTS single drops and runs; when a ring is full the
##   oldest fades out.
## - Pools grow under bodies (≤ 8, MultiMesh).
## - Gibs: severed parts and chunks as pooled rigid bodies (≤ 32), frozen
##   after a few seconds; they trail blood and stain where they land. A burst
##   body throws modelled pieces (ribs, spine, pelvis, organs, gut, meat;
##   assets/gore/gibs.gltf), a destroyed head its skull cap and jaw.
## Dismemberment rules and numbers: GoreConfig (data/gore/gore_default.tres).
## Wounds on bodies are painted by the enemy shader (src/ai/triad.gdshader),
## so they stick to the skin exactly; see EnemyBody.add_wound().
## Settings.gore_level: OFF (no blood), STANDARD, MAXIMUM (dismemberment,
## head shots that destroy the head, and GoreConfig's "Splatter and spurts":
## several gouts a wound, wounds that spurt, walls that run, bigger pools).

enum Level { OFF, STANDARD, MAXIMUM }

## Big stains: spatter behind a wound, under a wounded man, round a burst.
const MAX_SPLATS: int = 112
## Small stains: single drops where they landed, runs down walls, smears.
const MAX_SPOTS: int = 384
const MAX_POOLS: int = 14
## A gout's stain smaller than this (m) goes in the ring of small ones, so a
## pumping artery can't push the spatter behind a wound off the wall.
const SMALL_GOUT: float = 0.3
## Stains wider than this (m) are fitted to the surface they land on.
const FIT_MIN: float = 0.14
## Extra gouts traced in one physics tick, whatever hits in it (a shell of
## buckshot is nine wounds at once).
const GOUTS_PER_TICK: int = 7
## Raised from 14 (2026-11-11) for whole-body gibbing: one burst throws ~20
## pieces. Each is one draw call until it's recycled; see the perf-budget
## skill. When full, small chunks go before limbs and heads (`big`).
const MAX_GIBS: int = 32
## A gib this big (radius, m) is a limb or a head: kept over chunks.
const BIG_GIB: float = 0.075
const GIB_FREEZE_TIME: float = 4.0
const SPLAT_FADE_TIME: float = 1.0
## A drop's stain is this many times wider than the drop.
const STAIN_PER_DROP: float = 4.0
## Atlas cells (assets/gore/splat_atlas.png, 4 × 4).
const CELLS_IMPACT: Array[int] = [0, 1, 2, 3]
const CELLS_FORWARD: Array[int] = [4, 5, 6, 7]
const CELLS_ROUND: Array[int] = [8, 9]
const CELLS_LONG: Array[int] = [10, 11]
const CELLS_RUN: Array[int] = [12, 13]
const CELLS_SMEAR: Array[int] = [14, 15]
const DECAL_SHADER: Shader = preload("res://src/gore/blood_decal.gdshader")
const SPLAT_TEX: Texture2D = preload("res://assets/gore/splat_atlas.png")
const POOL_TEX: Texture2D = preload("res://assets/gore/pool.png")
const GIBS_SCENE: PackedScene = preload("res://assets/gore/gibs.gltf")
const FRAGMENTS: Array[StringName] = [&"gib_meat_a", &"gib_meat_b", &"gib_meat_c"]
const TORSO_GIBS: Array[StringName] = [&"gib_ribs", &"gib_spine", &"gib_pelvis", &"gib_organ_a", &"gib_organ_b",
		&"gib_gut", &"gib_meat_a", &"gib_meat_b", &"gib_meat_c", &"gib_ribs"]

## Render layer of the blood batches. The maps' lamps skip it: a batch spans
## the whole map, the Mobile renderer gives an object 8 lamps at most, and
## the 8 it picked were rarely the ones near the blood, which came out black
## on Chinatown (owner, 2026-12-22: "pretty tame even in maximum gore").
## Gore works out the lamp light where the blood is instead (lamp_light).
const BLOOD_LAYER: int = 1 << 15

## Dismemberment and gibbing numbers.
var config: GoreConfig = preload("res://data/gore/gore_default.tres")
## Bodies blown apart (tests, overlay).
var bursts: int = 0

## Tests switch effects off to stay deterministic.
var enabled: bool = true
## Counters for the debug overlay and tests.
var splats_placed: int = 0
var sprays_fired: int = 0

## Blood in the air.
var drops: BloodDrops
## The burst thrown out of a wound the moment a round goes in or out.
var bursts_fx: ImpactBursts

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _splat_mm: MultiMesh
var _splat_mat: ShaderMaterial
## The two rings of stains in the one MultiMesh: [first instance, size, used, next].
var _big: Array[int] = [0, MAX_SPLATS, 0, 0]
var _spots: Array[int] = [MAX_SPLATS, MAX_SPOTS, 0, 0]
var _fading: Dictionary[int, float] = {}
## What each stain slot holds (the MultiMesh's own copy can't be read back
## under the headless renderer): where, and [cell, alpha, clock, run time].
var _stain_xform: Array[Transform3D] = []
var _stain_data: PackedColorArray = PackedColorArray()
var _pool_mm: MultiMesh
var _pool_mat: ShaderMaterial
var _pools: Array[Pool] = []
var _pool_next: int = 0
var _gibs: Array[Gib] = []
var _moving_gibs: bool = false
var _surface_ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
## Modelled gib pieces by name, and their shared wet material.
var _gib_lib: Dictionary[StringName, Mesh] = {}
var _gib_mat: StandardMaterial3D
var _bone_mat: StandardMaterial3D


## A pool slot owns its flight state. Keep only the surface tag in
## metadata, where ballistics expects to find it.
class Gib:
	extends RigidBody3D
	var born: int
	var thrown_at: float
	var big: bool
	var radius: float
	var age: float
	var splatted: bool
	var trail: float
	var floor_y: float


class Pool:
	extends RefCounted
	var index: int = 0
	var basis: Basis
	var origin: Vector3
	var radius: float = 0.5
	var age: float = 0.0
	var grow_time: float = 6.0


func _ready() -> void:
	_rng.randomize()
	_splat_mm = _make_mm(MAX_SPLATS + MAX_SPOTS, SPLAT_TEX, 4.0, "BloodStains")
	_splat_mat = _splat_mm.mesh.surface_get_material(0) as ShaderMaterial
	_stain_xform.resize(MAX_SPLATS + MAX_SPOTS)
	_stain_data.resize(MAX_SPLATS + MAX_SPOTS)
	_hide_stains(MAX_SPLATS)
	_pool_mm = _make_mm(MAX_POOLS, POOL_TEX, 1.0, "BloodPools")
	_pool_mat = _pool_mm.mesh.surface_get_material(0) as ShaderMaterial
	drops = BloodDrops.new()
	add_child(drops)
	bursts_fx = ImpactBursts.new()
	add_child(bursts_fx)
	get_tree().scene_changed.connect(_on_scene_changed)


func _on_scene_changed() -> void:
	clear()
	EnemyBody.clear_caches()


## Weapon-specific gore (WeaponData.gore_style), e.g. the GX-4's corkscrew
## wound and electrocution. `body`: the enemy's body (null for props).
var gauss: GaussGore


## Arcs crawl over a body and it spasms (the Gauss slug, the arc projector).
func electrocute(body: EnemyBody) -> void:
	if not enabled or body == null:
		return
	if gauss == null:
		gauss = GaussGore.new()
		gauss.name = "GaussGore"
		add_child(gauss)
	gauss.electrocute(body)


## All human ballistic contacts use the same track. Special ammunition
## replaces the flow and the size of the channel, never paints a second one.
func wound(hit: BallisticHit, body: EnemyBody, zone: StringName, head: bool) -> void:
	var gun := hit.weapon
	var dep := hit.deposited()
	var through := hit.result == BallisticHit.Result.PENETRATED
	if is_on() and gun and gun.shard:
		body.add_soak(zone, hit.point, gun.shard.soak_m)
		if through:
			body.add_soak(zone, hit.exit_point, gun.shard.soak_m * gun.shard.exit_scale)
	elif is_on():
		var entry := clampf(0.011 + dep * 0.000006, 0.011, 0.024)
		body.add_wound(zone, hit.point, entry, false)
		if through:
			var size := clampf(0.02 + hit.energy_out * 0.000005, 0.02, 0.05)
			if hit.tissues & WoundTrack.VASCULAR:
				size *= 1.18
			body.add_wound(zone, hit.exit_point, size, true)
			# A shell opens one combined tear in Enemy._try_burst. Small
			# grazes and low-energy shots stay on the cheaper wound shader.
			if is_maximum() and gun and gun.pellets == 1 and gun.gore_style == &"" \
					and hit.damage.type == DamageInfo.Type.BALLISTIC and dep >= config.channel_min_j \
					and hit.point.distance_to(hit.exit_point) >= config.channel_min_m:
				var radius := config.channel_radius * clampf(sqrt(dep / 250.0), 0.8, 2.4)
				body.add_channel(zone, hit, radius)
	if gun and gun.gore_style != &"":
		special_hit(hit, body)
	else:
		flesh_hit(hit, sqrt(maxf(dep, 30.0) / 300.0), head)


func special_hit(hit: BallisticHit, body: EnemyBody) -> void:
	match hit.weapon.gore_style:
		&"rail":
			_rail_hit(hit, body)
		&"gauss":
			if gauss == null:
				gauss = GaussGore.new()
				gauss.name = "GaussGore"
				add_child(gauss)
			gauss.hit(hit, body)
		&"shard":
			_shard_hit(hit, body)


## A splinter: a slit across him where it went in, a longer one where it came
## out, and the blood leaves the way the edge threw it, in a flat sheet that
## writes a line on whatever it reaches.
func _shard_hit(hit: BallisticHit, body: EnemyBody) -> void:
	if not is_on():
		return
	var shard := hit.weapon.shard
	sprays_fired += 1
	var through := hit.result == BallisticHit.Result.PENETRATED
	var axis := hit.direction.normalized()
	# It tumbles in flight, so no two cuts lie the same way.
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
	var edge := side.rotated(axis, _rng.randf_range(-1.1, 1.1))
	var length := _rng.randf_range(shard.slit_m.x, shard.slit_m.y)
	body.add_gash(hit.zone(), hit.point, edge, length, shard.slit_width_m)
	var out := hit.exit_point if through else hit.point
	if through:
		body.add_gash(hit.zone(), out, edge, length * shard.exit_scale, shard.slit_width_m * 1.25)
	var floor_y := _floor_y(hit.point)
	var c := drops.clock
	var back := (hit.normal - axis * 0.4).normalized()
	bursts_fx.emit(c, hit.point, back, config.entry_reach * 0.8, config.entry_life, 0.022, false)
	drops.cone(hit.point, back, roundi(7 * _amount()), 1.6, 4.5, 38.0, 0.004, 0.011, 1.8, 1, Vector3.ZERO, floor_y)
	var heading := axis if through else back
	if through:
		bursts_fx.emit(c, out, axis, 0.26, config.exit_life * 0.8, 0.02, true)
	var count := roundi(shard.fan_drops * _amount() * (1.6 if is_maximum() else 1.0))
	for i: int in count:
		var swing := lerpf(-1.0, 1.0, (i + _rng.randf()) / float(count))
		var dir := (heading * cos(swing) + edge * sin(swing)).normalized()
		var size := _rng.randf_range(0.005, 0.016)
		drops.emit(out + edge * swing * length * 0.5, dir * _rng.randf_range(shard.fan_speed.x, shard.fan_speed.y), size,
				BloodDrops.drag_for(size, 0.7), i % 3 == 0, floor_y)


## A small entry kick, then the bulk of the displaced material follows the
## slug out. Only a measured exit cuts a tunnel. Use the existing torn edge
## so the wound follows the bone and never glows like a plasma burn.
func _rail_hit(hit: BallisticHit, body: EnemyBody) -> void:
	if not is_on():
		return
	if hit.result != BallisticHit.Result.PENETRATED:
		flesh_hit(hit, sqrt(maxf(hit.deposited(), 30.0) / 300.0), hit.zone() in [&"head", &"neck"])
		return
	var speed := clampf(hit.speed_out / hit.weapon.muzzle_velocity, 0.0, 1.0)
	var size := lerpf(0.55, 1.0, speed)
	body.add_channel(hit.zone(), hit, hit.weapon.tear_radius * size)
	sprays_fired += 1
	var c := drops.clock
	var floor_y := _floor_y(hit.point)
	var back := (hit.normal - hit.direction).normalized()
	bursts_fx.emit(c, hit.point, back, config.entry_reach * 0.48, config.entry_life * 0.6, 0.018, false)
	drops.cone(hit.point, back, roundi(6 * _amount()), 2.0, 6.0, 32.0, 0.003, 0.009, 2.0, 0, Vector3.ZERO, floor_y)
	var out := hit.exit_point
	var axis := hit.direction
	# Keep the sheet close to the exit. The narrow, individually moving
	# droplets carry the visible spray the rest of the way.
	bursts_fx.emit(c, out, axis, 0.19 * size, config.exit_life * 0.45, 0.019, true)
	drops.cone(out, axis, roundi(26 * _amount()), 8.0 * size, 22.0 * size, 8.0, 0.004, 0.014, 0.55,
			5, Vector3.ZERO, floor_y)
	drops.cone(out, axis, roundi(15 * _amount()), 3.0, 11.0 * size, 23.0, 0.003, 0.007, 1.8,
			1, Vector3.ZERO, floor_y)
	drops.emit(out, axis * 19.0 * size, 0.021, 0.3, true, floor_y, BloodDrops.MAX_FLIGHT, 0.68 * size)


# ------------------------------------------------------------------ lamps

## The map's lamps: position and range, colour × energy, falloff, and for a
## spot its direction and the cosine of its angle (-2: shines all round).
var _lamp_at: PackedVector4Array = PackedVector4Array()
var _lamp_color: PackedVector3Array = PackedVector3Array()
var _lamp_falloff: PackedFloat32Array = PackedFloat32Array()
var _lamp_dir: PackedVector4Array = PackedVector4Array()
var _lamps_read: bool = false
## Light blood gets anywhere on this map (its NightAtmosphere sets it; black
## where the sun or a room's own lights reach the blood).
var base_light: Color = Color(0, 0, 0)
## Lamp light worked out so far, by metre of the map.
var _lamp_cells: Dictionary[Vector3i, Color] = {}


func _read_lamps() -> void:
	_lamps_read = true
	for n: Node in get_tree().get_nodes_in_group(&"character_lights"):
		var l: Light3D = n as Light3D
		if l == null:
			continue
		var c: Color = l.light_color.srgb_to_linear() * l.light_energy
		_lamp_color.append(Vector3(c.r, c.g, c.b))
		var p: Vector3 = l.global_position
		var spot: SpotLight3D = l as SpotLight3D
		var omni: OmniLight3D = l as OmniLight3D
		if spot:
			var d: Vector3 = -spot.global_basis.z
			_lamp_at.append(Vector4(p.x, p.y, p.z, spot.spot_range))
			_lamp_falloff.append(spot.spot_attenuation)
			_lamp_dir.append(Vector4(d.x, d.y, d.z, cos(deg_to_rad(spot.spot_angle))))
		else:
			_lamp_at.append(Vector4(p.x, p.y, p.z, omni.omni_range if omni else 1.0))
			_lamp_falloff.append(omni.omni_attenuation if omni else 1.0)
			_lamp_dir.append(Vector4(0, 0, 0, -2.0))


## Light from the map's lamps at `p` (linear). Worked out once per metre of map.
func lamp_light(p: Vector3) -> Color:
	if not _lamps_read:
		_read_lamps()
	if _lamp_at.is_empty():
		return base_light
	var cell: Vector3i = Vector3i(p.round())
	if _lamp_cells.has(cell):
		return _lamp_cells[cell]
	var sum: Vector3 = Vector3.ZERO
	for i: int in _lamp_at.size():
		var at: Vector4 = _lamp_at[i]
		var to: Vector3 = p - Vector3(at.x, at.y, at.z)
		var d: float = to.length()
		if d >= at.w:
			continue
		var edge: float = 1.0 - pow(d / at.w, 4.0)
		var f: float = edge * edge * pow(maxf(d, 0.5), -_lamp_falloff[i])
		var dir: Vector4 = _lamp_dir[i]
		if dir.w > -1.5:
			f *= smoothstep(dir.w, lerpf(dir.w, 1.0, 0.5), to.dot(Vector3(dir.x, dir.y, dir.z)) / maxf(d, 0.01))
		sum += _lamp_color[i] * f
	sum *= config.lamp_gain
	var lit: Color = Color(minf(sum.x, 1.6), minf(sum.y, 1.6), minf(sum.z, 1.6)) + base_light
	_lamp_cells[cell] = lit
	return lit


## Blood about to leave `at`: the light the drops and bursts in the air get.
func _light_air(at: Vector3) -> void:
	var lit: Color = lamp_light(at)
	drops.set_lamp(lit)
	bursts_fx.set_lamp(lit)


func level() -> int:
	return Settings.gore_level if enabled else Level.OFF


func is_on() -> bool:
	return level() != Level.OFF


func is_maximum() -> bool:
	return level() == Level.MAXIMUM


## Stains on the world now (big ones and single drops).
func splat_count() -> int:
	return _big[2] + _spots[2]


func pool_count() -> int:
	return _pools.size()


## Drops in the air now.
func drop_count() -> int:
	return drops.live_count()


func gib_count() -> int:
	var n: int = 0
	for g: RigidBody3D in _gibs:
		if is_instance_valid(g) and g.visible:
			n += 1
	return n


func _amount() -> float:
	return config.blood_amount * (1.3 if is_maximum() else 1.0)


var _tick: int = -1
var _tick_wounds: int = 0
var _tick_gouts: int = 0


## × the drops of the next wound at Maximum (1 at Standard). Later pellets of
## the same tick add less each, and sustained fire thins itself out.
func _splatter() -> float:
	if not is_maximum():
		return 1.0
	_new_tick()
	var share: float = 1.0 / (1.0 + 0.3 * float(_tick_wounds))
	_tick_wounds += 1
	return config.splatter * share * drops.crowding()


func _new_tick() -> void:
	var now: int = Engine.get_physics_frames()
	if now != _tick:
		_tick = now
		_tick_wounds = 0
		_tick_gouts = 0


## Thick gouts thrown round `axis` (Maximum only): each flies as one heavy
## drop with a few beads strung out behind it, and leaves a fan of spatter
## where it comes down. `spread`: degrees off the axis.
func _throw_gouts(at: Vector3, axis: Vector3, count: int, spread: float, speed_min: float, speed_max: float,
		size: float, floor_y: float, inherit: Vector3 = Vector3.ZERO) -> void:
	if not is_maximum():
		return
	_new_tick()
	var side: Vector3 = _any_tangent(axis)
	for i: int in count:
		if _tick_gouts >= GOUTS_PER_TICK:
			return
		_tick_gouts += 1
		# Evenly round the axis, so they don't land on each other.
		var r: Vector3 = side.rotated(axis, TAU * (float(i) + _rng.randf_range(-0.3, 0.3)) / float(count))
		var d: Vector3 = axis.rotated(r, deg_to_rad(spread * _rng.randf_range(0.35, 1.0)))
		var v: Vector3 = d * _rng.randf_range(speed_min, speed_max) + inherit
		var stain: float = lerpf(config.gout_stain_min, config.gout_stain_max, _rng.randf()) * size
		drops.emit(at, v, 0.02 + 0.02 * stain, 0.32, true, floor_y, BloodDrops.MAX_FLIGHT, stain)
		for bead: int in 3:
			drops.emit(at, v * (0.94 - 0.07 * float(bead)), 0.017 - 0.003 * float(bead), 0.4, false, floor_y,
					BloodDrops.MAX_FLIGHT, 0.0, BloodDrops.KIND_STREAM)


## A round went into (and maybe out of) a body. `scale`: how violent (1 = a
## pistol round to the torso). Owner, 2026-11-13: the moment of impact needs
## more punch, clearest in RX-9 slow motion: "the round clearly entering,
## exiting, throwing a blood splatter that's reasonably sized but brutal into
## a nearby object or surface" (Brutal Doom, Soldier of Fortune, but
## restrained, and cheap).
## - Entry: a small burst (ImpactBursts) and a fast back-spatter toward the
##   shooter.
## - Exit (the round went through): a fan burst along the round, a cone of
##   drops, a few dark bits of tissue, a fine spray on head shots and heavy
##   hits, and the gout: the bulk of what left, in one piece, carried to
##   whatever is behind, where it leaves the big stain.
## - No exit: a heavier burst at the entry and sometimes a drop falls.
## At Maximum (owner, 2026-12-22: "way more blood splatters and spurts... tame
## even in maximum gore") every part of that is bigger and longer, heavy drops
## come back at the shooter and mark the floor in front of the man, the exit
## throws several gouts and a second pulse, and a round that stays in him
## throws its gouts out of the entry.
func flesh_hit(hit: BallisticHit, scale: float, headshot: bool) -> void:
	if not is_on():
		return
	sprays_fired += 1
	var k: float = clampf(scale, 0.3, 4.0) * _amount()
	var vascular := (hit.tissues & WoundTrack.VASCULAR) != 0
	if vascular:
		k *= 1.2
	var incidence := clampf(-hit.normal.dot(hit.direction), 0.0, 1.0)
	# A graze shears along the skin. A square impact kicks back at the source.
	var back := (hit.normal * 0.76 + hit.direction * (0.46 - 0.72 * incidence)).normalized()
	var floor_y: float = _floor_y(hit.point)
	var through: bool = hit.result == BallisticHit.Result.PENETRATED
	var c: float = drops.clock
	var most: bool = is_maximum()
	# Counts only: how far and how fast stays with the round's own energy.
	var many: float = k * _splatter()
	var reach_x: float = config.burst_reach if most else 1.0
	var life_x: float = config.burst_life if most else 1.0
	# A brief, broad kick on the near side. A stopped round deposits all
	# its energy here.
	var entry: float = config.entry_reach * clampf(0.64 + 0.36 * k, 0.65, 1.6) * reach_x
	bursts_fx.emit(c, hit.point, back, entry * (1.0 if through else 1.2), config.entry_life * life_x, 0.032, false)
	drops.cone(hit.point, back, mini(roundi(6.0 * many), 44), 2.1, 5.0 + 1.7 * k, config.entry_cone_deg, 0.004, 0.013, 2.0,
			1 if k > 1.0 else 0, Vector3.ZERO, floor_y, 0.9)
	if most:
		# Heavy drops in an arc back toward the gun: the floor in front of him.
		var arc: Vector3 = (back + Vector3.UP * 0.3).normalized()
		drops.cone(hit.point, arc, clampi(roundi(3.5 * many), 3, 26), 1.6, 3.6 + 1.2 * k, 30.0, 0.009, 0.022, 0.7,
				clampi(roundi(1.6 * many), 2, 9), Vector3.ZERO, floor_y)
		_throw_gouts(hit.point, arc, 1 if through else 2 + int(k > 1.4), 34.0, 1.4, 3.4, 0.75, floor_y)
	if through:
		var axis := hit.point.direction_to(hit.exit_point)
		if axis.is_zero_approx():
			axis = hit.direction
		var carry := clampf(hit.speed_out / maxf(hit.speed_in, 1.0), 0.0, 1.0)
		var fast := sqrt(k) * lerpf(0.76, 1.16, carry)
		var cone := lerpf(24.0, 11.0, carry) * (1.4 if most else 1.0)
		var reach: float = clampf(0.22 + 0.1 * k, 0.22, 0.6) * reach_x
		var exit_life: float = (config.exit_life + 0.04 * fast) * life_x
		bursts_fx.emit(c, hit.exit_point, axis, reach, exit_life, 0.052, true)
		drops.cone(hit.exit_point, axis, mini(roundi(12.0 * many), 40 if not most else 88), 2.0, 5.0 + 4.5 * fast, cone,
				0.006, 0.022 if not most else 0.027, 0.9, clampi(roundi(3.0 * many), 2, 8 if not most else 15), Vector3.ZERO,
				floor_y)
		if most:
			# The channel closing behind the round squeezes out a second, slower pulse.
			bursts_fx.emit(c + 0.07, hit.exit_point, (axis + Vector3.DOWN * 0.18).normalized(), reach * 0.62, exit_life * 1.1,
					0.07, true)
			_throw_gouts(hit.exit_point, axis, config.gouts, 27.0, 3.6, 6.5 + 2.0 * fast, 0.7 + 0.2 * k, floor_y)
		# Bits of tissue: few, heavy, dark; they carry and leave their own marks.
		var bits: int = clampi(roundi(1.5 * many), 1, 5 if not most else 9)
		drops.cone(hit.exit_point, axis, bits, 3.0, 4.0 + 3.0 * fast, 12.0, 0.016,
				0.026, 0.35, mini(bits, 5), Vector3.ZERO, floor_y, BloodDrops.MAX_FLIGHT, BloodDrops.KIND_CHUNK)
		if headshot or k > 1.6:
			mist(hit.exit_point, axis, k)
		# The gout: the bulk of what leaves, in one piece, to the wall behind.
		var out: Vector3 = (axis + Vector3(0, _rng.randf_range(-0.03, 0.1), 0)).normalized()
		drops.emit(hit.exit_point, out * (6.5 + 2.5 * fast), 0.028 + 0.006 * k, 0.3, true, floor_y, BloodDrops.MAX_FLIGHT,
				clampf(0.38 + 0.2 * k, 0.38, 0.95) if not most else clampf(0.55 + 0.27 * k, 0.55, config.gout_max))
	elif _rng.randf() < 0.5:
		drip(hit.point, 0.012 + 0.003 * k)
	if headshot:
		drops.cone(hit.point, back + Vector3.UP * 0.35, mini(roundi(7.0 * many), 40), 1.0, 4.0 + 1.5 * k, 40.0, 0.006, 0.018,
				1.0, 2 if not most else 5, Vector3.ZERO, floor_y)
		_throw_gouts(hit.point, Vector3.UP, 2, 50.0, 2.5, 4.2, 0.8, floor_y)


## Blood flung from `at` along `dir` (a blow, a body hitting the ground, a
## piece torn off). `strength` ~ speed scale, `count` drops before the gore
## setting and the blood amount.
func spray(at: Vector3, dir: Vector3, strength: float, count: int) -> void:
	if not is_on() or count <= 0:
		return
	sprays_fired += 1
	var most: bool = is_maximum()
	var n: int = clampi(roundi(float(count) * _amount() * _splatter()), 1, 96 if most else 48)
	var floor_y: float = _floor_y(at)
	drops.cone(at, dir, n, 1.0 * strength, 5.5 * strength, 22.0 if not most else 28.0, 0.006, 0.016 + 0.004 * strength, 0.9,
			clampi(n / 5, 1, 6 if not most else 12), Vector3.ZERO, floor_y)
	if count >= 8 and not dir.is_zero_approx():
		_throw_gouts(at, dir.normalized(), 1 + mini(count / 12, 3), 26.0, 2.2 * strength, 4.8 * strength, 0.55 + 0.2 * strength,
				floor_y)


## Blood pumped out of a cut artery: a tight stream from `at` along `dir` at
## `speed` (Enemy.Bleeder calls this through each heartbeat). `stains` of the
## `count` drops are traced and mark where the stream comes down.
func spurt(at: Vector3, dir: Vector3, speed: float, count: int, stains: int, inherit: Vector3 = Vector3.ZERO,
		floor_y: float = -INF) -> void:
	if not is_on() or count <= 0:
		return
	if is_maximum():
		var n: int = maxi(roundi(float(count) * config.spurt_amount * drops.crowding()), 1)
		drops.cone(at, dir, n, speed * config.spurt_speed * 0.84, speed * config.spurt_speed * 1.05, 4.0, 0.007, 0.017,
				0.36, stains, inherit, floor_y, BloodDrops.MAX_FLIGHT, BloodDrops.KIND_STREAM)
		return
	drops.cone(at, dir, count, speed * 0.94, speed * 1.04, 2.2, 0.005, 0.012, 0.36,
			stains, inherit, floor_y, BloodDrops.MAX_FLIGHT, BloodDrops.KIND_STREAM)


## The height of one heartbeat (Maximum): the head of the stream comes down
## in one splash `stain` metres across, so an artery writes a row of arcs on
## the wall or the floor as the man turns and falls.
func pulse(at: Vector3, dir: Vector3, speed: float, stain: float, inherit: Vector3, floor_y: float) -> void:
	if is_maximum():
		drops.emit(at, dir * speed * config.spurt_speed + inherit, 0.02, 0.33, true, floor_y, BloodDrops.MAX_FLIGHT, stain)


## A fine spray: drops so small the air stops them within half a metre and
## they sink (head shots, heavy exits, a piece destroyed). No stains.
func mist(at: Vector3, dir: Vector3, strength: float) -> void:
	if not is_on():
		return
	var n: int = clampi(roundi(12.0 * strength * config.blood_amount), 6, 44)
	drops.cone(at, dir, n, 1.5, 5.0 + 2.5 * strength, 46.0, 0.003, 0.007, 3.2, 0, Vector3.ZERO, _floor_y(at), 0.9)


## One drop falling from `from` (a wound on a man who is still moving).
func drip(from: Vector3, size: float = 0.014) -> void:
	if not is_on():
		return
	drops.emit(from, Vector3(_rng.randf_range(-0.25, 0.25), 0.0, _rng.randf_range(-0.25, 0.25)), size, 0.4, true, _floor_y(from))


## A big stain on the world at `point` (normal `normal`), `size` metres
## across. With `along` (a direction across the surface) it is a fan of
## spatter thrown that way from `point`; without, an impact stain.
func splat(point: Vector3, normal: Vector3, size: float, along: Vector3 = Vector3.ZERO) -> void:
	if not is_on():
		return
	var n: Vector3 = normal.normalized()
	var x: Vector3 = along - n * along.dot(n)
	var s: float = size * _rng.randf_range(0.85, 1.15)
	var leaning: bool = x.length() > 0.05
	x = x.normalized() if leaning else _any_tangent(n)
	s = _fit(point, n, x, s, leaning)
	var ring: Array[int] = _big if s >= SMALL_GOUT else _spots
	if leaning:
		# The fan starts at the left of its cell: move the quad so it starts at `point`.
		_stain(ring, point + x * s * 0.34, n, x, s * 1.25, s, CELLS_FORWARD[_rng.randi() % CELLS_FORWARD.size()], 0.0)
	else:
		_stain(ring, point, n, x, s, s, CELLS_IMPACT[_rng.randi() % CELLS_IMPACT.size()], 0.0)


## The size a stain may have at `point` without hanging off the surface it's
## on (a table leg, a railing, the edge of a crate). Small ones aren't checked.
func _fit(point: Vector3, n: Vector3, x: Vector3, size: float, leaning: bool) -> float:
	if size < FIT_MIN:
		return size
	var y: Vector3 = n.cross(x)
	# A leaning stain is a fan that starts at `point` and reaches out along x.
	var ways: Array[Vector3] = [x * (0.8 if leaning else 0.36), y * 0.3, y * -0.3]
	if not leaning:
		ways.append(x * -0.36)
	var part: float = 1.0
	for way: Vector3 in ways:
		part = minf(part, _held(point, n, way * size))
	return maxf(size * part, FIT_MIN * 0.5)


## How much of the way along `reach` (0..1) there is still surface under it.
func _held(point: Vector3, n: Vector3, reach: Vector3) -> float:
	for part: float in [1.0, 0.55, 0.25]:
		var at: Vector3 = point + reach * part
		if not _ray(at + n * 0.05, at - n * 0.05).is_empty():
			return part
	return 0.0


## Blood wiped along the ground from `point` toward `along` (a crawling man).
func smear(point: Vector3, normal: Vector3, along: Vector3, length: float, width: float) -> void:
	if not is_on():
		return
	var n: Vector3 = normal.normalized()
	var x: Vector3 = along - n * along.dot(n)
	if x.length() < 0.01:
		return
	x = x.normalized()
	_stain(_spots, point + x * length * 0.3, n, x, length, width, CELLS_SMEAR[_rng.randi() % CELLS_SMEAR.size()], 0.0)


## Contact beneath the injured side, including ramps and steps. Never
## leave a floating streak between landings or at a ledge.
func drag_mark(at: Vector3, back: Vector3) -> void:
	if not is_on():
		return
	var floor_hit := _ray(at + Vector3.UP * 0.25, at + Vector3.DOWN * 0.36)
	if floor_hit.is_empty():
		return
	var point: Vector3 = floor_hit.position
	var normal: Vector3 = floor_hit.normal
	smear(point, normal, back, clampf(back.length() * 1.25, 0.23, 0.75), _rng.randf_range(0.17, 0.27))


## A drop reached a surface: the stain it leaves there. Its shape comes from
## how it hit: square on, a round stain; at an angle, a long one whose
## length is its width over the sine of the impact angle, tail pointing the
## way it was travelling. On a wall the bigger ones run.
func _on_landing(l: BloodDrops.Landing) -> void:
	var n: Vector3 = l.normal.normalized()
	var v: Vector3 = l.velocity
	var along: Vector3 = v - n * v.dot(n)
	var sin_a: float = clampf(absf(v.dot(n)) / maxf(v.length(), 0.01), 0.22, 1.0)
	if l.stain > 0.0:
		splat(l.point, n, l.stain, along if sin_a < 0.8 else Vector3.ZERO)
		if absf(n.y) < 0.5:
			_run(l.point, n, l.stain * 0.09)
			# A wide stain runs down in several places.
			var level_x: Vector3 = Vector3.UP.cross(n).normalized()
			for i: int in int(l.stain / 0.45) if is_maximum() else 0:
				var off: Vector3 = level_x * _rng.randf_range(-0.34, 0.34) + Vector3.DOWN * _rng.randf_range(-0.05, 0.2)
				_run(l.point + off * l.stain, n, l.stain * _rng.randf_range(0.03, 0.08))
		return
	var w: float = l.size * STAIN_PER_DROP * _rng.randf_range(0.85, 1.25)
	if w > 0.04 and absf(n.y) < 0.5:
		# A heavy drop on a post or the edge of a table: no wider or longer than that.
		var side: Vector3 = Vector3.UP.cross(n).normalized()
		w *= maxf(minf(_held(l.point, n, side * w * 0.6), _held(l.point, n, side * w * -0.6)), 0.25)
		w *= maxf(_held(l.point, n, along.normalized() * minf(w / sin_a, w * 4.5) * 0.8), 0.25)
	if sin_a > 0.8 or along.length() < 0.05:
		# The round drop fills 0.45 of its cell.
		_stain(_spots, l.point, n, _any_tangent(n), w / 0.45, w / 0.45, CELLS_ROUND[_rng.randi() % CELLS_ROUND.size()], 0.0)
	else:
		var x: Vector3 = along.normalized()
		var length: float = minf(w / sin_a, w * 4.5)
		# The long drop's body is 0.46 of its cell long and 0.22 wide, centred at 0.36.
		var qx: float = length / 0.46
		_stain(_spots, l.point + x * qx * 0.14, n, x, qx, w / 0.22, CELLS_LONG[_rng.randi() % CELLS_LONG.size()], 0.0)
	if absf(n.y) < 0.5 and l.size >= 0.013 and _rng.randf() < 0.6:
		_run(l.point, n, w)


## Blood running down a wall from `point`: uncovered from the top over a few seconds.
func _run(point: Vector3, n: Vector3, width: float) -> void:
	var up: Vector3 = Vector3.UP - n * n.y
	if up.length() < 0.2:
		return
	up = up.normalized()
	var x: Vector3 = up.cross(n).normalized()
	var h: float = clampf(width * _rng.randf_range(7.0, 13.0), 0.12, 0.7 if not is_maximum() else 1.05)
	# It stops where the wall does. None where there's no wall to run down.
	h *= _held(point, n, up * h * -0.85)
	if h < 0.05:
		return
	# The run's bead sits 0.13 down its cell, its trail is 0.1 of the cell wide.
	_stain(_spots, point - up * h * 0.37, n, x, maxf(width * 4.0, 0.08), h, CELLS_RUN[_rng.randi() % CELLS_RUN.size()],
			_rng.randf_range(2.5, 5.0), up)


## Writes a stain into a ring. `x`: its +X on the surface, `sx`/`sy`: size
## across (m), `run_time`: seconds a run takes to reach its end (0: all at
## once), `y`: its up, when it must be exact (runs).
func _stain(ring: Array[int], point: Vector3, n: Vector3, x: Vector3, sx: float, sy: float, cell: int, run_time: float,
		y: Vector3 = Vector3.ZERO) -> void:
	var size: int = ring[1]
	var i: int = ring[0] + ring[3]
	ring[3] = (ring[3] + 1) % size
	if ring[2] < size:
		ring[2] += 1
	else:
		# Ring full: the next-oldest starts fading so the cap holds without pops.
		_fading[ring[0] + ring[3]] = SPLAT_FADE_TIME
	_fading.erase(i)
	var yy: Vector3 = y if y != Vector3.ZERO else n.cross(x)
	_stain_xform[i] = Transform3D(Basis(x * sx, yy * sy, n), point + n * 0.003)
	_stain_data[i] = Color(float(cell), 1.0, drops.clock, run_time)
	_splat_mm.set_instance_transform(i, _stain_xform[i])
	_splat_mm.set_instance_custom_data(i, _stain_data[i])
	_splat_mm.set_instance_color(i, lamp_light(point + n * 0.4))
	if i + 1 > _splat_mm.visible_instance_count:
		_splat_mm.visible_instance_count = i + 1
	splats_placed += 1


## The stain in slot `i` (0 .. MAX_SPLATS - 1 big ones, then the single
## drops): its quad on the surface; a zero basis if the slot is empty.
func stain_transform(i: int) -> Transform3D:
	return _stain_xform[i]


## Its atlas cell (see CELLS_*), and the seconds a run takes (0: not a run).
func stain_cell(i: int) -> int:
	return roundi(_stain_data[i].r)


func stain_run_time(i: int) -> float:
	return _stain_data[i].a


func _any_tangent(n: Vector3) -> Vector3:
	var up: Vector3 = Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT
	return up.cross(n).normalized().rotated(n, _rng.randf() * TAU)


## Height of the floor under `at` (-INF if there is none within 3 m). Asked
## once for everything that throws blood, so it sets the light it flies in too.
func _floor_y(at: Vector3) -> float:
	_light_air(at)
	var res: Dictionary = _ray(at + Vector3.UP * 0.1, at + Vector3.DOWN * 3.0)
	if res.is_empty():
		return -INF
	var p: Vector3 = res["position"]
	return p.y


## Starts a pool growing under `at` (ray down to the floor).
func pool_under(at: Vector3, radius: float) -> void:
	if not is_on():
		return
	var res: Dictionary = _ray(at + Vector3.UP * 0.3, at + Vector3.DOWN * 1.5)
	if res.is_empty():
		return
	var n: Vector3 = res["normal"]
	var p: Pool
	if _pools.size() < MAX_POOLS:
		p = Pool.new()
		p.index = _pools.size()
		_pools.append(p)
	else:
		p = _pools[_pool_next]
		_pool_next = (_pool_next + 1) % MAX_POOLS
	var up: Vector3 = Vector3.FORWARD if absf(n.y) > 0.95 else Vector3.UP
	var x: Vector3 = up.cross(n).normalized().rotated(n, _rng.randf() * TAU)
	p.basis = Basis(x, n.cross(x), n)
	var hit_at: Vector3 = res["position"]
	p.origin = hit_at + n * (0.0035 + 0.0002 * float(p.index))
	p.radius = radius * _rng.randf_range(0.85, 1.2)
	p.age = 0.0
	p.grow_time = 7.0 if is_maximum() else 9.0
	_pool_mm.visible_instance_count = _pools.size()
	_pool_mm.set_instance_custom_data(p.index, Color(0.0, 1.0, drops.clock, 0.0))
	_pool_mm.set_instance_color(p.index, lamp_light(p.origin + n * 0.4))
	_place_pool(p)


## Throws a gib: `mesh` posed at `xform`, with velocity, bleeding as it flies.
## Returns the body (or null when gore is off).
func throw_gib(mesh: Mesh, xform: Transform3D, velocity: Vector3, spin: Vector3, radius: float,
		material: Material = null, mesh_scale: float = 1.0) -> RigidBody3D:
	if not is_on() or mesh == null:
		return null
	var g: Gib
	if _gibs.size() < MAX_GIBS:
		g = _new_gib()
		_gibs.append(g)
	else:
		g = _oldest_gib(radius < BIG_GIB)
		if g == null:
			return null  # every slot holds a limb or a head: skip the chunk
	_gib_serial += 1
	g.born = _gib_serial
	g.thrown_at = drops.clock
	g.big = radius >= BIG_GIB
	var mi: MeshInstance3D = g.get_node(^"Mesh") as MeshInstance3D
	mi.mesh = mesh
	mi.material_override = material
	mi.scale = Vector3.ONE * mesh_scale
	# A box the size of the piece, round its middle (gib meshes are centred
	# on their own middle: EnemyBody.gib_mesh), so it lands and stops
	# where it looks like it should instead of rolling on a ball.
	var cs: CollisionShape3D = g.get_node(^"Shape") as CollisionShape3D
	var box: BoxShape3D = cs.shape as BoxShape3D
	var aabb: AABB = mesh.get_aabb()
	box.size = (aabb.size * mesh_scale).max(Vector3.ONE * 0.04)
	cs.position = aabb.get_center() * mesh_scale
	g.radius = radius
	g.freeze = false
	g.visible = true
	g.collision_layer = Ballistics.LAYER_DEBRIS
	g.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_DEBRIS
	g.global_transform = xform
	g.reset_physics_interpolation()
	g.linear_velocity = velocity
	g.angular_velocity = spin
	g.mass = clampf(radius * 20.0, 0.3, 5.0)
	g.splatted = false
	g.trail = 0.0
	g.floor_y = _floor_y(xform.origin)
	g.age = 0.0
	_moving_gibs = true
	return g


var _gib_serial: int = 0


## A limb or head that has lain this long (s) can be recycled for a chunk.
const GIB_KEEP_TIME: float = 20.0


## The gib to recycle. One that was cleared away first. Else the oldest
## small one. Else, for a limb or a head, the oldest of all; for a chunk,
## the oldest limb that has lain for GIB_KEEP_TIME (a chunk never pushes
## out a limb that just landed, but a long fight mustn't end with every
## slot held by old limbs and nothing left for a burst to throw).
func _oldest_gib(small: bool) -> Gib:
	var best: Gib = null
	var best_any: Gib = null
	for g: Gib in _gibs:
		if not g.visible:
			return g
		if best_any == null or g.born < best_any.born:
			best_any = g
		if not g.big and (best == null or g.born < best.born):
			best = g
	if best:
		return best
	if small:
		return best_any if drops.clock - best_any.thrown_at > GIB_KEEP_TIME else null
	return best_any


## The modelled gib meshes (loaded once).
func gib_piece(name: StringName) -> Mesh:
	if _gib_lib.is_empty():
		var root: Node = GIBS_SCENE.instantiate()
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			_gib_lib[StringName(mi.name)] = mi.mesh
		root.free()
		_gib_mat = StandardMaterial3D.new()
		_gib_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		_gib_mat.vertex_color_use_as_albedo = true
		_gib_mat.roughness = 0.28
		_gib_mat.metallic_specular = 0.6
	return _gib_lib.get(name)


func _gib_radius(m: Mesh) -> float:
	return clampf(m.get_aabb().size.length() * 0.35, 0.03, 0.12)


## A head blown apart: skull cap, jaw and chunks thrown, blood up and out in
## every direction (it comes down as a ring of drops), a fine spray.
func burst_head(at: Vector3, velocity: Vector3) -> void:
	if not is_maximum():
		return
	var dir: Vector3 = velocity.normalized() if velocity.length() > 0.1 else Vector3.UP
	for piece: StringName in [&"gib_skull", &"gib_jaw"]:
		var m: Mesh = gib_piece(piece)
		if m:
			var v: Vector3 = (dir + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.2, 0.9), _rng.randf_range(-0.6, 0.6))).normalized()
			throw_gib(m, Transform3D(Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)), at),
					v * maxf(velocity.length(), 4.0) * _rng.randf_range(0.6, 1.1), _spin(18.0), _gib_radius(m), _gib_mat)
	burst_chunks(at, dir + Vector3.UP * 0.3, 5, 6.0)
	sprays_fired += 1
	var k: float = config.blood_amount * config.splatter * drops.crowding()
	var floor_y: float = _floor_y(at)
	bursts_fx.emit(drops.clock, at, (dir + Vector3.UP * 0.7).normalized(), 0.62, 0.34, 0.05, false)
	bursts_fx.emit(drops.clock + 0.05, at, dir, 0.85, 0.38, 0.06, true)
	drops.cone(at, dir + Vector3.UP * 0.5, roundi(34.0 * k), 1.5, 8.0, 60.0, 0.007, 0.026, 0.8, 16, Vector3.ZERO, floor_y)
	drops.cone(at, Vector3.UP, roundi(14.0 * k), 1.0, 5.2, 80.0, 0.007, 0.022, 0.8, 7, Vector3.ZERO, floor_y)
	mist(at, dir, 2.2)
	drops.emit(at, (dir + Vector3.UP * 0.25).normalized() * 7.0, 0.032, 0.35, true, floor_y, BloodDrops.MAX_FLIGHT, 0.95)
	_tick_gouts = 0
	_throw_gouts(at, (dir + Vector3.UP * 0.35).normalized(), 6, 62.0, 2.8, 7.0, 1.0, floor_y)


## A torso blown apart: ribs, spine, pelvis, organs, gut and meat flung out,
## blood thrown all round (it lands on everything near), a pool where it stood.
## `rise`: how much of it goes up, of what usually does.
func burst_torso(at: Vector3, velocity: Vector3, track: BallisticHit = null, rise: float = 1.0) -> void:
	if not is_on():
		return
	bursts += 1
	sprays_fired += 1
	var push: Vector3 = velocity.limit_length(8.0)
	if is_maximum():
		var twist := track != null and track.weapon != null and track.weapon.gore_style == &"gauss" \
				and track.result == BallisticHit.Result.PENETRATED
		var axis := track.point.direction_to(track.exit_point) if twist else Vector3.ZERO
		var radial := _any_tangent(axis) if not axis.is_zero_approx() else Vector3.ZERO
		var n: int = mini(config.gib_torso_pieces, TORSO_GIBS.size())
		for i: int in n:
			var m: Mesh = gib_piece(TORSO_GIBS[i])
			if m == null:
				continue
			var out: Vector3 = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.1, 1.0) * rise, _rng.randf_range(-1, 1)).normalized()
			var v: Vector3 = push * 0.5 + out * config.gib_speed * _rng.randf_range(0.5, 1.2)
			var at_i: Vector3 = at + out * 0.12 + Vector3.DOWN * 0.1 * float(i % 3)
			var spin := _spin(14.0)
			if twist and not axis.is_zero_approx():
				# Carry the actual rib, organ and gut meshes round the same
				# axis as the GX-4 wake, then let gravity separate them.
				var t := (float(i) + 0.5) / float(n)
				var r := radial.rotated(axis, t * TAU * 1.5)
				at_i = track.point.lerp(track.exit_point, t) + r * 0.095
				v = axis * (4.0 + 4.0 * t) + axis.cross(r) * 4.6 + r * 1.7 + Vector3.UP * 1.6
				spin = axis * 19.0 + spin * 0.35
			throw_gib(m, Transform3D(Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)), at_i),
					v, spin, _gib_radius(m), _gib_mat)
		burst_chunks(at, push.normalized() + Vector3.UP * 0.4, 4, config.gib_speed * lerpf(0.5, 1.0, rise))
	var most: bool = is_maximum()
	var k: float = _amount() * (config.splatter * 0.75 * drops.crowding() if most else 1.0)
	var floor_y: float = _floor_y(at)
	# All round and upward: three wide cones a third of a turn apart, carried by the push.
	var turn: float = _rng.randf() * TAU
	for i: int in 3:
		var a: float = turn + TAU * float(i) / 3.0
		var d: Vector3 = Vector3(cos(a), _rng.randf_range(0.3, 0.9) * rise, sin(a)).normalized()
		drops.cone(at, d, roundi(26.0 * k), 2.0, 9.5, 20.0 + 35.0 * rise, 0.008, 0.026, 0.7, 5 if not most else 9, push * 0.4, floor_y)
		# A gout each way: the big stains on the walls and floor round it.
		drops.emit(at, d * _rng.randf_range(5.0, 8.0) + push * 0.4, 0.034, 0.35, true, floor_y, BloodDrops.MAX_FLIGHT,
				_rng.randf_range(0.4, 0.65) * (1.7 if most else 1.0))
		if most:
			bursts_fx.emit(drops.clock + 0.03 * float(i), at, d, 1.15, 0.42, 0.07, i > 0)
	mist(at, Vector3.UP, 2.4)
	_tick_gouts = 0
	_throw_gouts(at, Vector3.UP, 7, 80.0, 3.0 * rise, 7.5 * rise, 1.25, floor_y, push * 0.4)
	pool_under(at, 0.8 if not most else 1.3)


func _spin(k: float) -> Vector3:
	return Vector3(_rng.randf_range(-k, k), _rng.randf_range(-k, k), _rng.randf_range(-k, k))


## Chunks of bone and flesh (a head destroyed by a heavy round).
func burst_chunks(at: Vector3, dir: Vector3, count: int, speed: float) -> void:
	if not is_maximum():
		return
	# Reuse the torn fragment meshes. The pale chips pick up a bone
	# material without allocating a box mesh on every impact.
	if not _bone_mat:
		_bone_mat = StandardMaterial3D.new()
		_bone_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		_bone_mat.albedo_color = Color(0.72, 0.56, 0.45)
		_bone_mat.roughness = 0.37
	for i: int in count:
		var mesh := gib_piece(FRAGMENTS[_rng.randi() % FRAGMENTS.size()])
		if not mesh:
			continue
		var bone := i % 3 == 0
		var sz := _rng.randf_range(0.014, 0.024 if bone else 0.042)
		var scale := sz / maxf(mesh.get_aabb().size.length() * 0.5, 0.001)
		var v := (dir.normalized() + Vector3(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.2, 1.0), _rng.randf_range(-0.8, 0.8))).normalized()
		throw_gib(mesh, Transform3D(Basis.from_euler(_spin(PI)), at), v * speed * _rng.randf_range(0.4, 1.0),
				_spin(20.0), sz, _bone_mat if bone else _gib_mat, scale)


# ------------------------------------------------------------------ plasma (docs/design.md §4.9)

## A plasma bolt struck flesh: no gunshot spray, a burn. Sparks of molten
## matter and greasy smoke where it went in; burned clean `through`, cooked
## pieces and a thin, half-boiled spray blow out of the back.
func plasma_hit(hit: BallisticHit, charge: float, through: bool) -> void:
	Fx._emit(&"sparks", hit.point, hit.normal, Color(1.0, 0.62, 0.22, 1.0), 10 + roundi(22.0 * charge), 1.0 + 1.4 * charge)
	Fx._emit(&"smoke", hit.point, Vector3.UP, Color(0.2, 0.18, 0.17, 0.4), 2 + roundi(3.0 * charge), 0.6)
	Sfx.play_at(&"plasma_flesh", hit.point, 0.0, 0.1)
	if not is_on():
		return
	sprays_fired += 1
	var floor_y: float = _floor_y(hit.point)
	if through:
		var out: Vector3 = hit.point + hit.direction * 0.32
		Fx._emit(&"sparks", out, hit.direction, Color(1.0, 0.5, 0.15, 1.0), 26, 2.4)
		Fx._emit(&"smoke", out, hit.direction, Color(0.16, 0.14, 0.13, 0.45), 4, 1.2)
		drops.cone(out, hit.direction, roundi(10.0 * charge * _amount()) + 2, 1.6, 4.0 + 3.0 * charge, 22.0, 0.004, 0.012,
				1.4, 1, Vector3.ZERO, floor_y, 0.6)
		charred_chunks(out, hit.direction, 2 + roundi(3.0 * charge), 4.0 + 5.0 * charge, 4.0)
	else:
		drops.cone(hit.point, hit.normal, roundi(4.0 * _amount()), 1.0, 2.0, 35.0, 0.003, 0.008, 2.0, 0, Vector3.ZERO,
				floor_y, 0.6)


var _char_mat: StandardMaterial3D


## Burned pieces thrown from `at` along `dir`: black, glowing at the edges;
## the first couple go on burning where they land for `burn_s` seconds.
func charred_chunks(at: Vector3, dir: Vector3, count: int, speed: float, burn_s: float) -> void:
	if not is_maximum():
		return
	if _char_mat == null:
		_char_mat = StandardMaterial3D.new()
		_char_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		_char_mat.albedo_color = Color(0.035, 0.028, 0.022)
		_char_mat.roughness = 0.92
		_char_mat.emission_enabled = true
		_char_mat.emission = Color(1.0, 0.3, 0.05)
		_char_mat.emission_energy_multiplier = 0.55
	for i: int in count:
		var sz: float = _rng.randf_range(0.025, 0.055)
		var mesh: Mesh = gib_piece(FRAGMENTS[i % FRAGMENTS.size()])
		var scale: float = sz / 0.05
		if mesh == null:
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(sz, sz * 0.7, sz)
			mesh = box
			scale = 1.0
		var v: Vector3 = (dir.normalized() + Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.1, 0.9), _rng.randf_range(-0.7, 0.7))).normalized()
		var g: RigidBody3D = throw_gib(mesh, Transform3D(Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)), at),
				v * speed * _rng.randf_range(0.5, 1.0), Vector3(_rng.randf_range(-15, 15), _rng.randf_range(-15, 15), 0), sz, _char_mat, scale)
		if g and i < 2 and burn_s > 0.0:
			Fx.burn_at(g, at, Vector3.UP, burn_s, true)


## Spots start at MAX_SPLATS, so the first spot also submits every earlier
## slot. Zero those transforms once, then only the ones used since clear().
## Spots and pools always fill from their first slot, without gaps.
func _hide_stains(used: int) -> void:
	_splat_mm.visible_instance_count = 0
	var gone := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
	_stain_xform.fill(gone)
	for i: int in used:
		_splat_mm.set_instance_transform(i, gone)


func clear() -> void:
	# Read again at the next blood: this may be another map.
	_lamps_read = false
	_lamp_at.clear()
	_lamp_color.clear()
	_lamp_falloff.clear()
	_lamp_dir.clear()
	_lamp_cells.clear()
	_hide_stains(_big[2])
	_big[2] = 0
	_big[3] = 0
	_spots[2] = 0
	_spots[3] = 0
	_fading.clear()
	_pools.clear()
	_pool_mm.visible_instance_count = 0
	drops.clear()
	bursts_fx.clear()
	if gauss != null:
		gauss.clear()
	for g: RigidBody3D in _gibs:
		if is_instance_valid(g):
			g.visible = false
			g.freeze = true
			g.collision_layer = 0  # hidden gibs mustn't stop rounds (throw_gib turns it back on)
			g.collision_mask = 0
			g.global_position = Vector3(0, -500, 0)
	_moving_gibs = false


func _process(delta: float) -> void:
	for l: BloodDrops.Landing in drops.advance(delta):
		_on_landing(l)
	if splat_count() > 0:
		_splat_mat.set_shader_parameter(&"now", drops.clock)
	bursts_fx.set_clock(drops.clock)
	if not _pools.is_empty():
		_pool_mat.set_shader_parameter(&"now", drops.clock)
	if not _fading.is_empty():
		for i: int in _fading.keys():
			var left: float = _fading[i] - delta
			var c: Color = _stain_data[i]
			c.g = maxf(left / SPLAT_FADE_TIME, 0.0)
			_stain_data[i] = c
			_splat_mm.set_instance_custom_data(i, c)
			if left <= 0.0:
				_fading.erase(i)
			else:
				_fading[i] = left
	for p: Pool in _pools:
		if p.age < p.grow_time:
			p.age += delta
			_place_pool(p)
	if _moving_gibs:
		_age_gibs(delta)


func _place_pool(p: Pool) -> void:
	var t: float = clampf(p.age / p.grow_time, 0.0, 1.0)
	var r: float = p.radius * (0.15 + 0.85 * (1.0 - pow(1.0 - t, 2.5)))
	_pool_mm.set_instance_transform(p.index, Transform3D(Basis(p.basis.x * r * 2.0, p.basis.y * r * 2.0, p.basis.z), p.origin))


## Flying pieces trail drops for their first second and a half (more the
## bigger and faster they are) and stain where they first touch down.
func _age_gibs(delta: float) -> void:
	_moving_gibs = false
	for g: Gib in _gibs:
		if not is_instance_valid(g) or not g.visible or g.freeze:
			continue
		g.age += delta
		var v: Vector3 = g.linear_velocity
		if g.age < 1.5 and g.radius >= 0.03 and v.length() > 1.5:
			g.trail += delta * (10.0 + 160.0 * g.radius) * config.blood_amount
			while g.trail >= 1.0:
				g.trail -= 1.0
				var side: Vector3 = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 1), _rng.randf_range(-1, 1)) * 0.8
				var size: float = _rng.randf_range(0.006, 0.014)
				drops.emit(g.global_position, v * 0.55 + side, size, BloodDrops.drag_for(size, 0.9), _rng.randf() < 0.25, g.floor_y)
		if not g.splatted and g.get_contact_count() > 0 and g.age > 0.05:
			g.splatted = true
			var res: Dictionary = _ray(g.global_position + Vector3.UP * 0.2, g.global_position + Vector3.DOWN * 0.6)
			if not res.is_empty():
				var at: Vector3 = res["position"]
				var nrm: Vector3 = res["normal"]
				splat(at, nrm, 0.16 + 0.3 * g.radius, v if v.length() > 2.0 else Vector3.ZERO)
		if g.age > GIB_FREEZE_TIME and v.length() < 0.6:
			g.freeze = true
		else:
			_moving_gibs = true


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	if not is_inside_tree():
		return {}
	_surface_ray.from = from
	_surface_ray.to = to
	return get_world_3d().direct_space_state.intersect_ray(_surface_ray)


func _make_mm(count: int, tex: Texture2D, cells: float, node_name: String) -> MultiMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = DECAL_SHADER
	mat.set_shader_parameter(&"atlas", tex)
	mat.set_shader_parameter(&"cells", cells)
	quad.material = mat
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.top_level = true
	mmi.layers = BLOOD_LAYER
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 100, 400))
	add_child(mmi)
	return mm


func _new_gib() -> Gib:
	var g := Gib.new()
	g.collision_layer = Ballistics.LAYER_DEBRIS
	g.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_DEBRIS
	g.contact_monitor = true
	g.max_contacts_reported = 2
	g.continuous_cd = true
	g.set_meta(&"surface", &"flesh")
	# Wet meat: grips, doesn't bounce, stops tumbling soon.
	var pm: PhysicsMaterial = PhysicsMaterial.new()
	pm.friction = 1.0
	pm.bounce = 0.05
	pm.rough = true
	g.physics_material_override = pm
	g.angular_damp = 1.5
	g.linear_damp = 0.2
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = BoxShape3D.new()
	g.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Mesh"
	# No shadows: up to 32 gibs would add a shadow pass draw each.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	g.top_level = true
	SmoothMotion.on(g)
	add_child(g)
	return g
