class_name TestRoom
extends Node3D
## Range 7. BLOCKS drives collision, navigation, shadow proxies and the art
## generator at raw_assets/levels/range/build.py. Rebuild after layout changes.
## Two levels (mezzanine on the north side), cover crates,
## mantle ledges of 1.0/1.5/2.0 m, a freestanding wall-run wall, pillars.
## Fixed capture cameras for tools/screenshot.sh; a benchmark sweep point.
##
## Units are metres; +Y up, -Z north. One CSGCombiner3D per material keeps
## draw calls low.

const SIZE: float = 32.0
const WALL_H: float = 6.0
const MEZZ_TOP: float = 3.5

## [material, size, centre, yaw_deg, pitch_deg]
const BLOCKS: Array = [
	# Floor and outer walls
	["floor", Vector3(32, 0.5, 32), Vector3(0, -0.25, 0), 0, 0],
	["wall", Vector3(33, 6, 0.5), Vector3(0, 3, -16.25), 0, 0],
	["wall", Vector3(33, 6, 0.5), Vector3(0, 3, 16.25), 0, 0],
	["wall", Vector3(0.5, 6, 32), Vector3(16.25, 3, 0), 0, 0],
	["wall", Vector3(0.5, 6, 32), Vector3(-16.25, 3, 0), 0, 0],
	# Mezzanine (second level) along the north wall, with pillars and a low parapet
	["floor", Vector3(32, 0.4, 8), Vector3(0, MEZZ_TOP - 0.2, -12), 0, 0],
	["wall", Vector3(0.6, 3.1, 0.6), Vector3(-10, 1.55, -8.4), 0, 0],
	["wall", Vector3(0.6, 3.1, 0.6), Vector3(0, 1.55, -8.4), 0, 0],
	["wall", Vector3(0.6, 3.1, 0.6), Vector3(10, 1.55, -8.4), 0, 0],
	["prop", Vector3(6, 1.0, 0.3), Vector3(-6, MEZZ_TOP + 0.5, -8.15), 0, 0],
	["prop", Vector3(6, 1.0, 0.3), Vector3(5, MEZZ_TOP + 0.5, -8.15), 0, 0],
	# Ramp up to the mezzanine (east side, ~25 degrees)
	["floor", Vector3(3, 0.3, 8.6), Vector3(13.5, 1.65, -4.2), 0, 24],
	# Freestanding wall-run wall (west side)
	["wall", Vector3(0.5, 5, 14), Vector3(-9, 2.5, 6), 0, 0],
	# Mantle ledges along the west wall: 1.0, 1.5, 2.0 m
	["prop", Vector3(2, 1.0, 2), Vector3(-15, 0.5, -4), 0, 0],
	["prop", Vector3(2, 1.5, 2), Vector3(-15, 0.75, -1), 0, 0],
	["prop", Vector3(2, 2.0, 2), Vector3(-15, 1.0, 2), 0, 0],
	# Cover crates
	["prop", Vector3(1.2, 1.2, 1.2), Vector3(-3, 0.6, 2), 0, 0],
	["prop", Vector3(2.4, 1.2, 1.2), Vector3(3, 0.6, -2), 15, 0],
	["prop", Vector3(1.2, 1.2, 1.2), Vector3(6, 0.6, 6), 30, 0],
	["prop", Vector3(1.2, 2.4, 1.2), Vector3(-4, 1.2, 10), 0, 0],
	["prop", Vector3(3, 1.0, 0.6), Vector3(8, 0.5, 11), 0, 0],
	# Partition with a doorway (south-east)
	["wall", Vector3(5, 4, 0.4), Vector3(8.5, 2, 8), 0, 0],
	["wall", Vector3(4, 4, 0.4), Vector3(15, 2, 8), 0, 0],
]

## Ballistic surface of each collision material (data/surfaces/).
const SURFACES: Dictionary[String, StringName] = {"floor": &"concrete", "wall": &"concrete", "prop": &"crate"}

## Fixed capture cameras: name -> [position, look-at target]
const CAPTURE_CAMERAS: Dictionary = {
	"CapOverview": [Vector3(13, 9, 14), Vector3(-2, 0, -4)],
	"CapMezzanine": [Vector3(-12, 5.2, -13), Vector3(6, 1, 6)],
	"CapFloor": [Vector3(0, 1.65, 13), Vector3(0, 1.4, -10)],
	"CapPenLane": [Vector3(4.2, 2.2, 6.2), Vector3(10.5, 0.9, 0.8)],
	"CapRange": [Vector3(-1.5, 2.6, 6.0), Vector3(-2.0, 0.9, -5.0)],
	"CapWalls": [Vector3(0.5, 1.9, 2.0), Vector3(5.0, 1.0, -6.0)],
	"CapDummy": [Vector3(1.2, 1.55, 0.7), Vector3(1.5, 1.2, -1.0)],
	"CapGore": [Vector3(-1.6, 1.4, 1.2), Vector3(1.2, 0.4, -1.6)],
	"CapBodies": [Vector3(-5.2, 1.5, 2.2), Vector3(-7.6, 0.5, -1.2)],
	"CapSever": [Vector3(-3.6, 1.5, 6.2), Vector3(-5.6, 0.4, 3.6)],
}

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SPAWN: Vector3 = Vector3(0, 0, 12)
const BENCH_POINT: Vector3 = Vector3(0, 0, 3)

## Boot camp on the main menu: the next time the range loads, it runs boot camp.
static var boot_camp_pending: bool = false
const BOOT_CAMP_LOADOUT: String = "res://data/body/loadout_default.tres"

var player: Player
var shooting_range: ShootingRange
## The guided sequence (docs/design.md §8.11), or null.
var boot_camp: BootCamp
var wave_mode: WaveMode
var whip_practice: WhipPractice
var combat_hud: CombatHud
var _bench: FrameBench
var _hud: Node
var _bench_yaw0: float = 0.0
var _quit_after_bench: bool = false


func _ready() -> void:
	VoiceBank.preload_all()
	# The range and its waves bypass RollingSpawner's wardrobe prep.
	for voice: StringName in VoiceLines.CAST:
		VoiceBank.preload_voice(voice)
	_build_geometry()
	_build_lighting()
	_build_capture_cameras()
	shooting_range = ShootingRange.new()
	shooting_range.name = "ShootingRange"
	add_child(shooting_range)
	Sfx.enter_map("test_room", 0.6)
	var camp: bool = boot_camp_pending or "--boot-camp" in OS.get_cmdline_user_args()
	boot_camp_pending = false
	player = PLAYER_SCENE.instantiate() as Player
	if camp:
		# The default body whatever the loadout screen saved: RX-9 on D-left, GX-4 on D-down.
		player.loadout = (load(BOOT_CAMP_LOADOUT) as BodyLoadout).copy()
	add_child(player)
	player.global_position = SPAWN
	player.spawn_point = SPAWN
	player.set_view(0.0, 0.0)
	player.aim_assist = AimAssist.new(load("res://data/input/aim_assist.tres") as AimAssistConfig)
	# Tuning the owner saved on the phone (pause menu → Gun tuning).
	if not CaptureDirector.is_capturing():
		TuningMenu.load_saved_all(player.weapon(), player.aim_assist.config)
		player.weapon().apply_tuning.call_deferred()
	_bench = FrameBench.new()
	add_child(_bench)
	_bench.finished.connect(_on_bench_finished)
	_hud = preload("res://src/ui/hud.gd").new()
	_hud.set("bench", _bench)
	_hud.set("weapon", player.weapon())
	add_child(_hud)
	combat_hud = CombatHud.new()
	combat_hud.player = player
	add_child(combat_hud)
	wave_mode = WaveMode.new()
	wave_mode.name = "WaveMode"
	wave_mode.room = self
	add_child(wave_mode)
	EventBus.wave_mode_requested.connect(wave_mode.toggle)
	EventBus.benchmark_requested.connect(start_benchmark)
	if camp:
		start_boot_camp.call_deferred()
	elif not CaptureDirector.is_capturing() or "--act=practice" in OS.get_cmdline_user_args():
		whip_practice = WhipPractice.new()
		whip_practice.room = self
		add_child(whip_practice)
	# `-- --bench=<seconds>`: run the benchmark at startup and quit (cloud/CI use).
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--waves":
			wave_mode.start.call_deferred()
		if arg == "--god":
			player.invulnerable = true
		if arg == "--demo=gauss":
			var gauss: GaussDemo = GaussDemo.new()
			gauss.room = self
			add_child(gauss)
		elif arg.begins_with("--demo=active:"):
			var ad: ActivesDemo = ActivesDemo.new()
			ad.room = self
			ad.part_id = arg.trim_prefix("--demo=active:")
			add_child(ad)
		elif arg == "--demo=gore-lineup":
			var gl: GoreLineup = GoreLineup.new()
			gl.room = self
			add_child(gl)
		elif arg == "--demo=impact":
			var im: ImpactDemo = ImpactDemo.new()
			im.room = self
			add_child(im)
		elif arg == "--demo=splatter":
			var sp: SplatterDemo = SplatterDemo.new()
			sp.player = player
			add_child(sp)
		elif arg == "--demo=wardrobe":
			var wl: WardrobeLineup = WardrobeLineup.new()
			wl.room = self
			add_child(wl)
		elif arg == "--demo=grenade":
			var gr: GrenadeDemo = GrenadeDemo.new()
			gr.room = self
			add_child(gr)
		elif arg == "--demo=gore":
			var gd: GoreDemo = GoreDemo.new()
			gd.room = self
			add_child(gd)
		elif arg == "--demo=grenadier":
			var gn: GrenadierDemo = GrenadierDemo.new()
			gn.room = self
			add_child(gn)
		elif arg == "--demo=hatchet":
			var hd: HatchetDemo = HatchetDemo.new()
			hd.room = self
			add_child(hd)
		elif arg == "--demo=flamer":
			var fd: FlamerDemo = FlamerDemo.new()
			fd.room = self
			add_child(fd)
		elif arg == "--demo=mg42_team":
			var mtd: Mg42TeamDemo = Mg42TeamDemo.new()
			mtd.room = self
			add_child(mtd)
		elif arg == "--demo=boss" or arg == "--demo=boss-intro":
			var bd: BossDemo = BossDemo.new()
			bd.room = self
			bd.intro = arg == "--demo=boss-intro"
			add_child(bd)
		elif arg.begins_with("--demo=newguns:"):
			var ng: NewGunsDemo = NewGunsDemo.new()
			ng.room = self
			ng.shot = arg.trim_prefix("--demo=newguns:")
			add_child(ng)
		elif arg.begins_with("--demo=aug:"):
			var ag: AugDemo = AugDemo.new()
			ag.room = self
			ag.shot = arg.trim_prefix("--demo=aug:")
			add_child(ag)
		elif arg.begins_with("--demo=magnum44:"):
			var mg: Magnum44Demo = Magnum44Demo.new()
			mg.room = self
			mg.shot = arg.trim_prefix("--demo=magnum44:")
			add_child(mg)
		elif arg.begins_with("--demo=flamethrower:"):
			var fd: FlamethrowerDemo = FlamethrowerDemo.new()
			fd.room = self
			fd.shot = arg.trim_prefix("--demo=flamethrower:")
			add_child(fd)
		elif arg.begins_with("--demo=ironstave:"):
			var isd: IronstaveDemo = IronstaveDemo.new()
			isd.room = self
			isd.shot = arg.trim_prefix("--demo=ironstave:")
			add_child(isd)
		elif arg == "--demo=kestrel":
			var kestrel := preload("res://src/core/debug/kestrel_demo.gd").new()
			kestrel.room = self
			add_child(kestrel)
		elif arg in ["--demo=fenrir", "--demo=fenrir:rebound"]:
			var fenrir: FenrirDemo = FenrirDemo.new()
			fenrir.room = self
			fenrir.rebound = arg.ends_with(":rebound")
			add_child(fenrir)
		elif arg.begins_with("--demo=hati:") or arg.begins_with("--demo=splinter:"):
			var hati: HatiDemo = HatiDemo.new()
			hati.room = self
			hati.folder = arg.trim_prefix("--demo=hati:").trim_prefix("--demo=splinter:")
			if arg.begins_with("--demo=splinter:"):
				hati.gun = "K-40 Splinter"
			hati.process_mode = Node.PROCESS_MODE_ALWAYS
			add_child(hati)
		elif arg.begins_with("--demo=pilot:"):
			var pilot_demo: PilotDemo = PilotDemo.new()
			pilot_demo.room = self
			pilot_demo.folder = arg.trim_prefix("--demo=pilot:")
			pilot_demo.process_mode = Node.PROCESS_MODE_ALWAYS
			add_child(pilot_demo)
		elif arg.begins_with("--demo=hammer:"):
			var hammer_demo := HammerDemo.new()
			hammer_demo.map = self
			hammer_demo.player = player
			hammer_demo.folder = arg.trim_prefix("--demo=hammer:")
			hammer_demo.process_mode = Node.PROCESS_MODE_ALWAYS
			add_child(hammer_demo)
		elif arg.begins_with("--demo=bolter:"):
			var bd: BolterDemo = BolterDemo.new()
			bd.room = self
			bd.shot = arg.trim_prefix("--demo=bolter:")
			add_child(bd)
		elif arg.begins_with("--demo=mp40:"):
			var m40: Mp40Demo = Mp40Demo.new()
			m40.room = self
			m40.shot = arg.trim_prefix("--demo=mp40:")
			add_child(m40)
		elif arg.begins_with("--demo=spas12:") or arg.begins_with("--demo=mossberg500:"):
			var sp: Spas12Demo = Spas12Demo.new()
			sp.room = self
			sp.shot = arg.get_slice(":", 1)
			if arg.begins_with("--demo=mossberg500:"):
				sp.gun = "Mossberg 500"
			add_child(sp)
		elif arg.begins_with("--demo=wall:"):
			var wall: WallDemo = WallDemo.new()
			wall.room = self
			wall.mode = arg.trim_prefix("--demo=wall:")
			add_child(wall)
		elif arg == "--demo=slide":
			var sd: SlideDemo = SlideDemo.new()
			sd.room = self
			add_child(sd)
		elif arg == "--demo=dropkick":
			var dkd: DropkickDemo = DropkickDemo.new()
			dkd.room = self
			add_child(dkd)
		elif arg == "--demo=clinch" or arg == "--demo=clinch_shield":
			var cd: ClinchDemo = ClinchDemo.new()
			cd.room = self
			cd.mode = arg.trim_prefix("--demo=")
			add_child(cd)
		elif arg.begins_with("--demo=tumble:"):
			var td: TumbleDemo = TumbleDemo.new()
			td.room = self
			td.shot = arg.trim_prefix("--demo=tumble:")
			add_child(td)
		elif arg == "--demo=cinema":
			var cine: CinemaDemo = CinemaDemo.new()
			cine.room = self
			add_child(cine)
		elif arg in ["--demo=snatch", "--demo=snatch_guns"]:
			var snd: SnatchDemo = SnatchDemo.new()
			snd.guns_only = arg == "--demo=snatch_guns"
			snd.room = self
			add_child(snd)
		elif arg.begins_with("--demo="):
			var demo: GunplayDemo = GunplayDemo.new()
			demo.room = self
			demo.mode = arg.trim_prefix("--demo=")
			add_child(demo)
		if arg.begins_with("--bench="):
			_quit_after_bench = true
			start_benchmark.call_deferred(arg.trim_prefix("--bench=").to_float())


## Boot camp (docs/design.md §8.11) in this room.
func start_boot_camp() -> BootCamp:
	if boot_camp and is_instance_valid(boot_camp):
		return boot_camp
	boot_camp = BootCamp.new()
	boot_camp.name = "BootCamp"
	boot_camp.room = self
	add_child(boot_camp)
	return boot_camp


func _process(_delta: float) -> void:
	if _bench.is_running():
		# One slow full turn with a gentle pitch wave: the same view sequence every run.
		var t: float = _bench.progress()
		player.set_view(_bench_yaw0 + TAU * t, -0.12 + 0.1 * sin(t * TAU * 2.0))


func start_benchmark(duration_sec: float) -> void:
	player.input_enabled = false
	player.invulnerable = true
	player.global_position = BENCH_POINT
	player.velocity = Vector3.ZERO
	_bench_yaw0 = 0.0
	_bench.start(duration_sec)


func _on_bench_finished(result: Dictionary) -> void:
	player.input_enabled = true
	player.invulnerable = false
	Settings.store_bench_result(result)
	EventBus.benchmark_finished.emit(result)
	_hud.call("show_bench_done", result)
	if _quit_after_bench:
		print("bench: ", JSON.stringify(result))
		get_tree().quit()


func _build_geometry() -> void:
	var combiners: Dictionary[String, CSGCombiner3D] = {}
	# Keep the original CSG solids as low-poly shadow casters. The detailed
	# shell shares their dimensions, with one surface for the whole yard.
	for key: String in SURFACES:
		var combiner: CSGCombiner3D = CSGCombiner3D.new()
		combiner.name = "Geo_" + key
		combiner.use_collision = true
		combiner.set_meta(&"surface", SURFACES[key])
		combiner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(combiner)
		combiners[key] = combiner
	for block: Array in BLOCKS:
		var key: String = block[0]
		var yaw_deg: float = block[3]
		var pitch_deg: float = block[4]
		var box: CSGBox3D = CSGBox3D.new()
		box.size = block[1]
		box.position = block[2]
		box.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
		combiners[key].add_child(box)


func _build_lighting() -> void:
	# Compatibility lights in sRGB. Match the Vulkan exposure so sunlit
	# targets and the printed markings keep their contrast on OpenGL.
	var compatibility: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var env: Environment = Environment.new()
	var sky_mat: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
	sky_mat.panorama = load("res://assets/env/sky/jungle_day.png") as Texture2D
	sky_mat.energy_multiplier = 0.84
	var sky: Sky = Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.41 if compatibility else 0.54
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.575, 0.637, 0.708)
	env.fog_density = 0.0021
	env.fog_sky_affect = 0.12
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-41, -48, 0)
	sun.light_energy = 0.39 if compatibility else 1.29
	sun.light_color = Color(1.0, 0.921, 0.786)
	sun.shadow_enabled = true  # the only shadow-casting light (CLAUDE.md §8)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	# Two warm fill lights under the mezzanine; no shadows. Total dynamic lights: 3.
	for x: float in [-7.0, 7.0]:
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.position = Vector3(x, 2.8, -12)
		lamp.light_color = Color(1.0, 0.75, 0.45)
		lamp.light_energy = 2.0
		lamp.omni_range = 9.0
		add_child(lamp)


func _build_capture_cameras() -> void:
	for cam_name: String in CAPTURE_CAMERAS:
		var spec: Array = CAPTURE_CAMERAS[cam_name]
		var cam: Camera3D = Camera3D.new()
		cam.name = cam_name
		cam.fov = 60.0
		cam.current = false
		add_child(cam)
		var from: Vector3 = spec[0]
		var target: Vector3 = spec[1]
		cam.look_at_from_position(from, target)
		cam.add_to_group(&"capture_cameras")
