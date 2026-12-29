extends Node
## Player-facing settings, saved to user://settings.cfg. Autoloaded as Settings.
## Also registers the default input actions at startup.
##
## The renderer can't change while running: it is written to the project
## settings override file (application/config/project_settings_override) and
## applies the next time the app starts.

signal changed

## Extra room for the display cutout and system bars in canvas units.
## The reticle, scope and world-space indicators keep the full viewport.
signal hud_insets_changed
## The buttons, their pictures or the controller changed (Glyphs): prompts
## that only draw once redraw on this.
signal prompts_changed
var hud_insets: Vector4 = Vector4.ZERO

const SETTINGS_PATH: String = "user://settings.cfg"
const OVERRIDE_PATH: String = "user://settings_override.cfg"
const RENDER_SCALES: Array[float] = [0.7, 0.8, 0.9, 1.0]
## 40 is three refreshes of the 120 Hz screen: evenly paced, a fallback
## when 60 can't hold (optimization overhaul P-02).
const FPS_CAPS: Array[int] = [60, 40, 30]
const RENDERERS: Array[String] = ["mobile", "gl_compatibility"]
## Android frame pacing (Swappy) modes (optimization overhaul P-01). Read at
## start, so it goes through the override file like the renderer.
## 0: honours the frame cap, never lowers it. 1 and 2: may lower the target
## by themselves until they find a rate the phone holds (2 is the engine
## default). Pick the steadier one on the phone.
const PACING_SETTING: String = "display/window/frame_pacing/android/swappy_mode"
const PACING_MODES: Array[int] = [2, 0, 1]
const PACING_NAMES: Array[String] = ["Fixed (honours the cap)", "Auto, pipelined", "Auto (engine default)"]
## The engine builds its shaders for the project's edge smoothing while a map
## loads, so the player's choice goes into the override file for the next
## start: changing it mid-game works, but may hitch once.
const MSAA_SETTING: String = "anti_aliasing/quality/msaa_3d"
const LOOK_PRESETS: Array[String] = ["standard", "linear", "precise"]
## Look speed multipliers offered in the pause menu (on top of the preset).
const LOOK_SPEEDS: Array[float] = [0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.15, 1.3, 1.5]

var render_scale: float = 1.0
## Lower the 3D resolution (down to 60 %) when the GPU can't hold the frame
## cap; render_scale is then the most it uses (playtest 2026-11-05).
var adaptive_resolution: bool = true
var adaptive: AdaptiveResolution
var max_fps: int = 60
## Drop to an even 40 or 30 when 60 can't be held (FramePacer).
var steady_frames: bool = true
## Fresh players start with a clear HUD. Existing profiles keep their preference.
var overlay_visible: bool = false
## Godot's bloom. Off by default: on the Moto G it cost 3.2 ms of a 17.9 ms
## frame (map cost test, 2026-11-07) and side-by-side captures of Chinatown
## with and without it are nearly identical. Levels read this.
var bloom: bool = false
## Gore.Level: 0 off, 1 standard, 2 maximum (dismemberment). Maximum by default in the prototype.
var gore_level: int = 2
var look_preset: String = "standard"
## Multiplies stick look speed (pause menu → Look speed).
var look_sensitivity: float = 1.0
## Vertical field of view in degrees. 60 vertical ≈ 104 horizontal on the 20:9 target phone.
var vertical_fov: float = 60.0
## Score volume: 0 off, 1 low, 2 medium, 3 full (MusicDirector.LEVEL_DB).
var music_level: int = 3
## Guns, impacts and other effects, independent of voices and the score.
var effects_level: int = 3
## Enemy voice callout volume: 0 off, 1 low, 2 medium, 3 full.
var voice_level: int = 3
## Friendly handler radio volume: 0 off, 1 low, 2 medium, 3 full.
var radio_level: int = 3
## Null uses each map's defaults. An empty custom selection is free practice.
var sandbox_roster: SandboxRoster

## Choices added with the polish plan (docs/polish-plan.md, 2026-12-22). Each
## is an index into CHOICES; `cycle()`, `choice_name()`, saving and loading
## read that table, so a new choice needs a variable and one line there.
## B1: edges. Applied to the root viewport by apply().
var anti_aliasing: int = 1
## B5: how a lowered 3D resolution is stretched back to the screen.
var upscaler: int = 0
## B3: contrast. Deep keeps blacks and clears the near fog, Open lifts them.
var picture: int = 0
## F4: index into BRIGHTNESS_STEPS, see brightness_gain().
var brightness: int = 3
## E1: every rumble goes through this (Rumble).
var vibration: int = 2
## E2: shake, sway, landings and hit flinch. Recoil is gameplay and stays.
var camera_motion: int = 2
## D7: the mix for the phone's own speaker or for headphones.
var speaker: int = 0
var subtitle_size: int = 0
var subtitle_back: int = 1
## Hit markers and enemy marks.
var mark_colors: int = 0
var hud_text: int = 0
var aim_mode: int = 0
var sprint_mode: int = 0
var crouch_mode: int = 0
## Extra HUD margin on top of the phone's own cutout, in steps of SAFE_STEP.
var safe_margin: int = 0
## Button pictures in prompts.
var button_glyphs: int = 0

## F3: the button of every action (ControlMap), and move and look swapped.
var controls: Dictionary[StringName, int] = ControlMap.preset(ControlMap.Preset.DEFAULT)
var sticks_swapped: bool = false
var _glyphs_for: Glyphs.Style = Glyphs.Style.AUTO

const CHOICES: Dictionary[StringName, Array] = {
	&"anti_aliasing": ["Off", "4x MSAA", "SMAA"],
	&"upscaler": ["Soft", "Sharp"],
	&"picture": ["Deep", "Open"],
	&"brightness": ["-3", "-2", "-1", "0", "+1", "+2", "+3", "+4"],
	&"vibration": ["Off", "Low", "Full"],
	&"camera_motion": ["Off", "Reduced", "Full"],
	&"speaker": ["Auto", "Phone speaker", "Headphones"],
	&"subtitle_size": ["Normal", "Large", "Largest"],
	&"subtitle_back": ["None", "Soft", "Solid"],
	&"mark_colors": ["Standard", "Blue and orange", "High contrast"],
	&"hud_text": ["Normal", "Large", "Largest"],
	&"aim_mode": ["Hold", "Toggle"],
	&"sprint_mode": ["Toggle", "Hold"],
	&"crouch_mode": ["Hold", "Toggle"],
	&"safe_margin": ["None", "Small", "Medium", "Large", "Largest"],
	&"button_glyphs": ["Auto", "Xbox", "PlayStation", "Switch"],
}
## Canvas units per step of `safe_margin`, half of it at the top and bottom.
const SAFE_STEP: float = 16.0
const BRIGHTNESS_STEPS: Array[float] = [0.82, 0.88, 0.94, 1.0, 1.08, 1.16, 1.25, 1.35]

## Last benchmark per renderer: { "mobile": {...}, "gl_compatibility": {...} }
var bench_results: Dictionary = {}

var _look: LookConfig


func _ready() -> void:
	InputBindings.register_defaults()
	adaptive = AdaptiveResolution.new()
	adaptive.name = "AdaptiveResolution"
	add_child(adaptive)
	load_settings()
	apply()
	Input.joy_connection_changed.connect(_on_pad_changed)
	if OS.has_feature("mobile"):
		get_viewport().size_changed.connect(_update_insets)
		# A half turn can swap the side of the camera without a resize.
		# Check at low frequency, independently of game speed and pause.
		var timer := Timer.new()
		timer.process_mode = Node.PROCESS_MODE_ALWAYS
		timer.ignore_time_scale = true
		timer.timeout.connect(_update_insets)
		add_child(timer)
		timer.start(1.0)



## Intersect with the app window first. Some phones already inset it.
static func canvas_insets(window: Rect2i, safe: Rect2i, canvas: Vector2) -> Vector4:
	var area: Rect2i = window.intersection(safe)
	if not area.has_area() or not window.has_area():
		return Vector4.ZERO
	var scale: Vector2 = canvas / Vector2(window.size)
	var start: Vector2 = (Vector2(area.position - window.position) * scale).ceil()
	var end: Vector2 = (Vector2(window.end - area.end) * scale).ceil()
	return Vector4(start.x, start.y, end.x, end.y)


func _update_insets() -> void:
	var pad: Vector4 = Vector4.ZERO
	if OS.has_feature("mobile"):
		var window := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		pad = canvas_insets(window, DisplayServer.get_display_safe_area(), get_viewport().get_visible_rect().size)
	# F4: more room, for a case or a thumb over the edge.
	var extra: float = safe_margin * SAFE_STEP
	pad += Vector4(extra, extra * 0.5, extra, extra * 0.5)
	if pad != hud_insets:
		hud_insets = pad
		hud_insets_changed.emit()


func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	render_scale = cfg.get_value("video", "render_scale", render_scale)
	adaptive_resolution = cfg.get_value("video", "adaptive_resolution", adaptive_resolution)
	max_fps = cfg.get_value("video", "max_fps", max_fps)
	steady_frames = cfg.get_value("video", "steady_frames", steady_frames)
	vertical_fov = cfg.get_value("video", "vertical_fov", vertical_fov)
	overlay_visible = cfg.get_value("debug", "overlay_visible", overlay_visible)
	bloom = cfg.get_value("video", "bloom_v2", bloom)
	var gore: int = cfg.get_value("video", "gore_level", gore_level)
	gore_level = clampi(gore, 0, 2)
	var music: int = cfg.get_value("audio", "music_level", music_level)
	music_level = clampi(music, 0, 3)
	var effects: int = cfg.get_value("audio", "effects_level", effects_level)
	effects_level = clampi(effects, 0, 3)
	var voice: int = cfg.get_value("audio", "voice_level", voice_level)
	voice_level = clampi(voice, 0, 3)
	var radio: int = cfg.get_value("audio", "radio_level", radio_level)
	radio_level = clampi(radio, 0, 3)
	sandbox_roster = null
	var saved_roles: Variant = cfg.get_value("sandbox", "enemies", null)
	if saved_roles is PackedStringArray:
		var ids: PackedStringArray = saved_roles
		var selected: Array[String] = []
		selected.assign(Array(ids))
		sandbox_roster = SandboxRoster.new(selected)
	for id: StringName in CHOICES:
		var value: int = cfg.get_value("choices", id, get(id))
		set(id, clampi(value, 0, CHOICES[id].size() - 1))
	for action: StringName in controls:
		var code: int = cfg.get_value("controls", action, controls[action])
		if ControlMap.valid(code):
			controls[action] = code
	sticks_swapped = cfg.get_value("controls", "sticks_swapped", sticks_swapped)
	look_preset = cfg.get_value("input", "look_preset", look_preset)
	var sens: float = cfg.get_value("input", "look_sensitivity", look_sensitivity)
	look_sensitivity = clampf(sens, 0.2, 3.0)
	var bench: Variant = cfg.get_value("debug", "bench_results", {})
	if bench is Dictionary:
		bench_results = bench
	if look_preset not in LOOK_PRESETS:
		look_preset = LOOK_PRESETS[0]


func save_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("video", "render_scale", render_scale)
	cfg.set_value("video", "adaptive_resolution", adaptive_resolution)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("video", "steady_frames", steady_frames)
	cfg.set_value("video", "vertical_fov", vertical_fov)
	cfg.set_value("debug", "overlay_visible", overlay_visible)
	cfg.set_value("video", "bloom_v2", bloom)
	cfg.set_value("video", "gore_level", gore_level)
	cfg.set_value("audio", "music_level", music_level)
	cfg.set_value("audio", "effects_level", effects_level)
	cfg.set_value("audio", "voice_level", voice_level)
	cfg.set_value("audio", "radio_level", radio_level)
	if sandbox_roster:
		cfg.set_value("sandbox", "enemies", PackedStringArray(sandbox_roster.roles))
	for id: StringName in CHOICES:
		cfg.set_value("choices", id, get(id))
	for action: StringName in controls:
		cfg.set_value("controls", action, controls[action])
	cfg.set_value("controls", "sticks_swapped", sticks_swapped)
	cfg.set_value("debug", "bench_results", bench_results)
	cfg.set_value("input", "look_preset", look_preset)
	cfg.set_value("input", "look_sensitivity", look_sensitivity)
	var err: Error = cfg.save(SETTINGS_PATH)
	if err != OK:
		push_warning("Settings: could not save (%s)" % error_string(err))


func apply() -> void:
	# A benchmark owns the temporary frame cap and scale until it finishes.
	adaptive.configure(adaptive_resolution, render_scale)
	_update_insets()
	smooth_edges(get_tree().root)
	_look = load("res://data/input/look_%s.tres" % look_preset) as LookConfig
	ControlMap.apply(controls, sticks_swapped)
	_check_prompts()
	HudStyle.apply(mark_colors, hud_text, subtitle_size, subtitle_back)
	changed.emit()


func _on_pad_changed(_device: int, _connected: bool) -> void:
	_check_prompts()


var _controls_for: int = 0

## Prompts redraw only when something they show has changed.
func _check_prompts() -> void:
	Glyphs.forget()
	var now: int = hash([controls, sticks_swapped])
	if Glyphs.style() == _glyphs_for and now == _controls_for:
		return
	_glyphs_for = Glyphs.style()
	_controls_for = now
	prompts_changed.emit()


## F3: one of ControlMap's presets.
func use_control_preset(preset: ControlMap.Preset) -> void:
	controls = ControlMap.preset(preset)
	sticks_swapped = preset == ControlMap.Preset.LEFT_HANDED
	_commit()


func control_preset() -> ControlMap.Preset:
	return ControlMap.which(controls, sticks_swapped)


## Left and right step through the presets. From Custom, both ways lead to Default.
func cycle_control_preset(direction: int = 0) -> void:
	var now: int = control_preset()
	use_control_preset((0 if now == ControlMap.Preset.CUSTOM else _step(now, direction, ControlMap.Preset.CUSTOM)) as ControlMap.Preset)


## Moves `action` to `code`. With `swap`, whatever was there takes its old button.
func set_control(action: StringName, code: int, swap: bool) -> void:
	if swap:
		for other: StringName in ControlMap.clashes(_with(action, code), action):
			controls[other] = controls[action]
	controls[action] = code
	_commit()


func _with(action: StringName, code: int) -> Dictionary[StringName, int]:
	var map: Dictionary[StringName, int] = controls.duplicate()
	map[action] = code
	return map


## What sharing `code` would clash with (a warning before it's done).
func would_clash(action: StringName, code: int) -> Array[StringName]:
	return ControlMap.clashes(_with(action, code), action)


func toggle_sticks() -> void:
	sticks_swapped = not sticks_swapped
	_commit()


## Anti-aliasing for a viewport that shows the 3D world. MSAA is resolved
## inside the GPU's tiles; SMAA is three extra passes over the whole picture.
func smooth_edges(viewport: Viewport) -> void:
	viewport.msaa_3d = Viewport.MSAA_4X if anti_aliasing == 1 else Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if anti_aliasing == 2 else Viewport.SCREEN_SPACE_AA_DISABLED


func look_config() -> LookConfig:
	return _look


## Steps one of CHOICES. Direction 0 (A) goes round, left and right stop at the ends.
func cycle(id: StringName, direction: int = 0) -> void:
	var value: int = get(id)
	set(id, _step(value, direction, CHOICES[id].size()))
	if id == &"anti_aliasing":
		_store_override("rendering", MSAA_SETTING, 2 if anti_aliasing == 1 else 0)
	_commit()


func choice_name(id: StringName) -> String:
	var value: int = get(id)
	return str(CHOICES[id][value])


## Multiplier for the picture's final brightness (Environment adjustments).
func brightness_gain() -> float:
	return BRIGHTNESS_STEPS[brightness]


## 0..1: how strongly motors run.
func vibration_scale() -> float:
	return [0.0, 0.45, 1.0][vibration]


## 0..1: how much the view moves for anything that isn't recoil.
func motion_scale() -> float:
	return [0.0, 0.4, 1.0][camera_motion]


func cycle_render_scale(direction: int = 0) -> void:
	render_scale = next_in(RENDER_SCALES, render_scale, direction)
	_commit()


func toggle_adaptive_resolution() -> void:
	adaptive_resolution = not adaptive_resolution
	_commit()


func cycle_max_fps(direction: int = 0) -> void:
	var caps: Array[float] = []
	for c: int in FPS_CAPS:
		caps.append(float(c))
	max_fps = int(next_in(caps, float(max_fps), -direction))
	_commit()


func toggle_steady_frames() -> void:
	steady_frames = not steady_frames
	_commit()


func toggle_bloom() -> void:
	bloom = not bloom
	_commit()


func cycle_look_preset(direction: int = 1) -> void:
	var i: int = LOOK_PRESETS.find(look_preset)
	look_preset = LOOK_PRESETS[posmod(i + direction, LOOK_PRESETS.size())]
	_commit()


## Steps the look speed up (+1) or down (-1) through LOOK_SPEEDS, without wrapping.
func step_look_sensitivity(direction: int) -> void:
	var i: int = 0
	var best: float = INF
	for k: int in LOOK_SPEEDS.size():
		var d: float = absf(LOOK_SPEEDS[k] - look_sensitivity)
		if d < best:
			best = d
			i = k
	look_sensitivity = LOOK_SPEEDS[clampi(i + direction, 0, LOOK_SPEEDS.size() - 1)]
	_commit()


## A on the menu button: next step up, wrapping to the slowest after the fastest.
func cycle_look_sensitivity() -> void:
	if is_equal_approx(look_sensitivity, LOOK_SPEEDS[LOOK_SPEEDS.size() - 1]):
		look_sensitivity = LOOK_SPEEDS[0]
		_commit()
	else:
		step_look_sensitivity(1)


func cycle_gore_level(direction: int = 0) -> void:
	gore_level = _step(gore_level, direction, 3)
	_commit()


func gore_name() -> String:
	return ["Off", "Standard", "Maximum"][clampi(gore_level, 0, 2)]


func cycle_music_level(direction: int = 0) -> void:
	music_level = _step(music_level, direction, 4, -1)  # full → medium → low → off → full
	_commit()


func music_name() -> String:
	return ["Off", "Low", "Medium", "Full"][clampi(music_level, 0, 3)]


func cycle_effects_level(direction: int = 0) -> void:
	effects_level = _step(effects_level, direction, 4, -1)
	_commit()


func effects_name() -> String:
	return ["Off", "Low", "Medium", "Full"][clampi(effects_level, 0, 3)]


func cycle_voice_level(direction: int = 0) -> void:
	voice_level = _step(voice_level, direction, 4, -1)
	_commit()


func voice_name() -> String:
	return ["Off", "Low", "Medium", "Full"][clampi(voice_level, 0, 3)]


func cycle_radio_level(direction: int = 0) -> void:
	radio_level = _step(radio_level, direction, 4, -1)
	_commit()


func radio_name() -> String:
	return ["Off", "Low", "Medium", "Full"][clampi(radio_level, 0, 3)]


func set_overlay_visible(value: bool) -> void:
	overlay_visible = value
	_commit()


func store_bench_result(result: Dictionary) -> void:
	bench_results[current_renderer()] = result
	save_settings()
	changed.emit()


func current_renderer() -> String:
	return RenderingServer.get_current_rendering_method()


## Renderer that will be used on the next start.
func next_start_renderer() -> String:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(OVERRIDE_PATH) == OK:
		return str(cfg.get_value("rendering", "renderer/rendering_method.mobile", current_renderer()))
	return str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile", current_renderer()))


func cycle_next_start_renderer() -> String:
	var i: int = RENDERERS.find(next_start_renderer())
	var method: String = RENDERERS[(i + 1) % RENDERERS.size()]
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(OVERRIDE_PATH)  # missing file is fine
	cfg.set_value("rendering", "renderer/rendering_method", method)
	cfg.set_value("rendering", "renderer/rendering_method.mobile", method)
	var err: Error = cfg.save(OVERRIDE_PATH)
	if err != OK:
		push_warning("Settings: could not save renderer override (%s)" % error_string(err))
	return method


## Frame pacing mode in use (read at start).
func current_pacing_mode() -> int:
	var mode: int = ProjectSettings.get_setting(PACING_SETTING, 2)
	return mode


## Frame pacing mode that will be used on the next start.
func next_start_pacing_mode() -> int:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(OVERRIDE_PATH) == OK and cfg.has_section_key("display", "window/frame_pacing/android/swappy_mode"):
		var mode: int = cfg.get_value("display", "window/frame_pacing/android/swappy_mode", 2)
		return mode
	return current_pacing_mode()


func cycle_next_start_pacing_mode(direction: int = 1) -> int:
	var i: int = PACING_MODES.find(next_start_pacing_mode())
	var mode: int = PACING_MODES[posmod(i + direction, PACING_MODES.size())]
	_store_override("display", "window/frame_pacing/android/swappy_mode", mode)
	return mode


func _store_override(section: String, key: String, value: Variant) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(OVERRIDE_PATH)  # missing file is fine
	cfg.set_value(section, key, value)
	var err: Error = cfg.save(OVERRIDE_PATH)
	if err != OK:
		push_warning("Settings: could not save the %s override (%s)" % [key, error_string(err)])


static func pacing_name(mode: int) -> String:
	return PACING_NAMES[clampi(mode, 0, PACING_NAMES.size() - 1)]


## A cycles (direction 0). Directional input stops at each end so trying
## to lower a muted channel can't suddenly bring it back at full volume.
static func _step(value: int, direction: int, count: int, cycle: int = 1) -> int:
	return posmod(value + cycle, count) if direction == 0 else clampi(value + direction, 0, count - 1)


## Unknown values go to the first element.
static func next_in(values: Array[float], current: float, direction: int = 0) -> float:
	for i: int in values.size():
		if is_equal_approx(values[i], current):
			return values[_step(i, direction, values.size())]
	return values[0]


func _commit() -> void:
	save_settings()
	apply()
