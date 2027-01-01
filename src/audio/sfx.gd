extends Node3D
## Sound playback, pooled (CLAUDE.md §9.2). Autoloaded as Sfx.
##
## Banks are WAVs in assets/audio/sfx named `<bank>_<n>.wav`; a random
## variant plays each time. A gun's own banks use its `sound_prefix`
## ("mg42_shot") and fall back to the shared ones ("shot"). Shots have their
## own voice pool so 1,200 rpm can't cut off confirms and reload sounds. Gunfire
## and blasts, the operative's and everyone's, go through the "Tail" bus, where
## the place they're in answers (SoundMap, RoomEcho).
## Impacts are positional, heard from where the round landed.
## Pitch follows the time scale so hit-stop and slow motion sound right.
## Pellets hitting together share a confirmation and one impact per material.
##
## Who is heard when there's too much at once is a table, data/audio/mix.tres
## (SoundMix): threats have voices of their own and push the world and the
## music down, sounds too far to hear aren't played, a crowd of guns runs into
## one bed, and when the world's voices run out the least important gives way.

class VoiceToken:
	var mouth: AudioStreamPlayer3D
	var band: int
	var until: float
	var urgent: bool


const DIR: String = "res://assets/audio/sfx/"
const MIX: SoundMix = preload("res://data/audio/mix.tres")
const VOICES_3D: int = 12
## Things about to hurt you: never short of a voice.
const VOICES_THREAT: int = 3
const VOICES_2D: int = 8
## Four, because the fifth-last report is over: what's cut is 38 dB under the
## burst for the worst gun (the Glock at 1,200 rpm).
const VOICES_SHOT: int = 4
## How often the place around the operative is looked up (s).
const PLACE_EVERY: float = 0.2
const VOICES_TAIL: int = 3
## The operative's own footsteps: their own voices, so a run never steals a reload beat.
const VOICES_STEP: int = 3

var _banks: Dictionary[StringName, Array] = {}
var _last_variant: Dictionary[StringName, int] = {}
var _voices3d: Array[AudioStreamPlayer3D] = []
var _voices_threat: Array[AudioStreamPlayer3D] = []
var _voices2d: Array[AudioStreamPlayer] = []
var _voices_shot: Array[AudioStreamPlayer] = []
var _voices_tail: Array[AudioStreamPlayer] = []
var _voices_step: Array[AudioStreamPlayer] = []
var _voices_menu: Array[AudioStreamPlayer] = []
var _next_menu: int = 0
var _next_step: int = 0
var _next_shot: int = 0
var _next_tail: int = 0
var _next3d: int = 0
var _next2d: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## What the place gives back to gunfire: it lives on the Tail bus.
var _echo: RoomEcho = RoomEcho.new()
var _place_clock: Timer
## Match the reticle when one burst hits armor and an exposed target together.
const CONFIRM_PRIORITY: Dictionary[StringName, int] = {&"armor": 1, &"hit": 2, &"headshot": 3, &"kill": 4}
var _pending_confirms: Dictionary[int, StringName] = {}
var _confirm_volley: int = 0
var _confirm_rank: int = 0
var _pellet_tick: int = -1
var _pellet_banks: Dictionary[int, Array] = {}
var _last_ricochet: float = -10.0
## What the places on this map sound like; null off the maps.
var map: SoundMap
## Where there's no map: one plain room of the size the level asked for.
var _plain: SoundSpace = SoundSpace.new()
## Plates still ringing: where, and since when.
var _ringing: Array[Vector4] = []
var _crowd: GunCrowd = GunCrowd.new()
var _world_duck: SoundDuck = SoundDuck.new()
var _ambience_duck: SoundDuck = SoundDuck.new()
var _music_duck: SoundDuck = SoundDuck.new()
## Rain and machines under this roof (dB), on its way to the place's own.
var _outside_db: float = 0.0
## What each world voice is playing: its bank, and how loud it is at the ear.
var _playing3d: Array[StringName] = []
## Men speaking, and those waiting for a frame of their own to start in.
var _talking: Array[AudioStreamPlayer3D] = []
var _waiting: Array[AudioStreamPlayer3D] = []
var _tokens: Array[VoiceToken] = []
var _voice_frame: int = -1
var _heard3d: PackedFloat32Array = []
var _death_voices: Array[float] = []
var _muffle: AudioEffectLowPassFilter
const DEATH_VOICE_WINDOW: float = 0.6
const DEATH_VOICE_MAX: int = 2
## Seconds between ricochet whines (an MG42 burst along the street would chain them).
const RICOCHET_GAP: float = 0.35
## Only some glancing rounds are heard at all.
const RICOCHET_AUDIBLE: float = 0.4
## Casing landings: at most one per this many seconds (an MG42 burst drops 20 a second).
const CASING_GAP: float = 0.15
## Every world voice falls off the same way: full at 6 m, gone at 80.
const UNIT_SIZE: float = 6.0
const MAX_DISTANCE: float = 80.0
var _last_casing: float = -10.0


func _ready() -> void:
	_rng.randomize()
	SfxLoader.start(DIR)
	VoiceBank.start()
	_make_buses()
	# Small, single-variant graft cues. Resolve them before the first activation.
	for cue: StringName in [&"vj4_burn", &"ps2_pop", &"ps2_echo", &"ps2_flash", &"sr1_scan",
			&"ad9_beat", &"tv6_vent", &"gl2_reel", &"ej4_pulse", &"ba2_clamp", &"kr5_denied"]:
		bank(cue)
	for i: int in VOICES_3D + VOICES_THREAT:
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.bus = &"World" if i < VOICES_3D else &"Threat"
		p.unit_size = UNIT_SIZE
		p.max_distance = MAX_DISTANCE
		p.attenuation_filter_cutoff_hz = 9000.0
		p.area_mask = 0  # No sound areas anywhere: don't ask the physics for them.
		add_child(p)
		if i < VOICES_3D:
			_voices3d.append(p)
			_playing3d.append(&"")
			_heard3d.append(-80.0)
		else:
			_voices_threat.append(p)
	_crowd.setup(MIX, &"World", next_take(&"gun_crowd"))
	add_child(_crowd)
	for i: int in VOICES_2D:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_voices2d.append(p)
	for i: int in VOICES_SHOT:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"Tail"
		add_child(p)
		_voices_shot.append(p)
	for i: int in VOICES_STEP:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_voices_step.append(p)
	# Alternate two small voices so the latch can finish over the next tick.
	# Neither the pause flag nor a frozen blast filter should trap a menu sound.
	for i: int in 2:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"DirectSFX"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_voices_menu.append(p)
	for i: int in VOICES_TAIL:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"Tail"
		add_child(p)
		_voices_tail.append(p)
	_place_clock = Timer.new()
	_place_clock.wait_time = PLACE_EVERY
	_place_clock.ignore_time_scale = true
	_place_clock.timeout.connect(_look_around)
	add_child(_place_clock)
	enter_map("", 0.55)
	EventBus.ballistic_hit.connect(_on_hit)
	EventBus.target_hit.connect(_on_target_hit)
	EventBus.callout.connect(_on_callout)
	get_tree().scene_changed.connect(_on_scene_changed)
	Settings.changed.connect(_apply_bus_volumes)
	_apply_bus_volumes()
	apply_mix()


func _exit_tree() -> void:
	SfxLoader.stop()
	VoiceBank.stop()


## Every pooled voice stops, and what was making room comes back.
func hush() -> void:
	for p: AudioStreamPlayer3D in _voices3d + _voices_threat:
		p.stop()
	for pool: Array in [_voices2d, _voices_shot, _voices_tail, _voices_step]:
		for p: AudioStreamPlayer in pool:
			p.stop()
	for mouth: AudioStreamPlayer3D in _talking:
		if is_instance_valid(mouth):
			mouth.stop()
	_talking.clear()
	_waiting.clear()
	_tokens.clear()
	_crowd.clear()
	_world_duck.clear()
	_ambience_duck.clear()
	_music_duck.clear()
	_apply_ducks()


func _on_scene_changed() -> void:
	# A map change can happen while paused. Don't release the previous
	# scene's dry fire or ringing shot tail when the new map unpauses.
	hush()
	_pending_confirms.clear()
	_pellet_banks.clear()
	_ringing.clear()
	_confirm_volley = 0
	_confirm_rank = 0
	if _ring and _ring.playing:
		_ring.stop()
	_death_voices.clear()
	if _concuss > 0.0:
		_concuss = 0.0
		_apply_concuss()
	if _muffle != null:
		set_muffle(0.0)


## The map being played, by its scene's name; `size` (0..1) is the one room it
## is if it has no SoundMap.
func enter_map(scene: String, size: float) -> void:
	map = SoundMap.of(scene)
	_plain.room_size = clampf(size, 0.0, 1.0)
	_plain.damping = lerpf(0.3, 0.6, _plain.room_size)
	_enter_place(map.space if map else _plain, true)
	if map and not map.zones.is_empty():
		_place_clock.start()
	else:
		_place_clock.stop()


## Where the operative stands now decides what a shot sounds like.
func _look_around() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if map and camera:
		_enter_place(map.space_at(camera.global_position))


func _enter_place(space: SoundSpace, at_once: bool = false) -> void:
	if space == _echo.space and not at_once:
		return
	_echo.enter(space, at_once)
	if at_once:
		_outside_db = space.outside_db
		_apply_ducks()
	set_process(true)


func bank(name: StringName) -> Array:
	if not _banks.has(name):
		var streams: Array = SfxLoader.take(name)
		if not streams.is_empty() or SfxLoader.is_done():
			_banks[name] = streams
			return streams
		for i: int in range(1, 9):
			var path: String = "%s%s_%d.wav" % [DIR, name, i]
			if not ResourceLoader.exists(path):
				break
			streams.append(load(path))
		_banks[name] = streams
	return _banks[name]


## The gun's bank for `name`: prefix + name if it exists, else that of the
## gun whose handling it borrows, else the shared one.
func weapon_bank(data: WeaponData, name: StringName) -> StringName:
	if not data.sound_prefix.is_empty():
		var own: StringName = StringName(data.sound_prefix + String(name))
		if not bank(own).is_empty():
			return own
	if not data.handling_sounds.is_empty() and name != &"shot" and name != &"tail":
		var lent: StringName = StringName(data.handling_sounds + String(name))
		if not bank(lent).is_empty():
			return lent
	return name


## Own-gun shot, plus the room tail when `with_tail` (automatic guns rate-limit it).
## `extra_db`: per-shot change (a railgun shot on a half-charged capacitor is quieter).
func play_shot(data: WeaponData, with_tail: bool = true, extra_db: float = 0.0) -> void:
	_play_pool(_voices_shot, _next_shot, weapon_bank(data, &"shot"), data.shot_volume_db + extra_db, 0.04)
	_next_shot = (_next_shot + 1) % _voices_shot.size()
	if with_tail:
		_play_pool(_voices_tail, _next_tail, weapon_bank(data, &"tail"), _echo.space.tail_db + data.shot_volume_db, 0.05)
		_next_tail = (_next_tail + 1) % _voices_tail.size()
	_duck(_ambience_duck, MIX.gun_ducks_ambience_db, MIX.gun_hold)


## Reload beats, dry fire etc. for this gun (non-positional).
func play_weapon(data: WeaponData, name: StringName, volume_db: float = 0.0) -> void:
	play_ui(weapon_bank(data, name), volume_db)


## Skip the previous take without re-rolling during automatic fire. Remember
## each bank separately so playing a tail does not reset the shot sequence.
func next_take(name: StringName) -> AudioStream:
	var streams: Array = bank(name)
	if streams.is_empty():
		return null
	if streams.size() == 1:
		return streams[0]
	var last: int = _last_variant.get(name, -1)
	var index: int = _rng.randi_range(0, streams.size() - (2 if last >= 0 else 1))
	if last >= 0 and index >= last:
		index += 1
	_last_variant[name] = index
	return streams[index]


func _play_pool(pool: Array[AudioStreamPlayer], index: int, name: StringName, volume_db: float,
		pitch_rand: float, pitch_floor: float = 0.0) -> AudioStreamPlayer:
	var stream: AudioStream = next_take(name)
	if stream == null or pool.is_empty():
		return null
	var p: AudioStreamPlayer = pool[index]
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = maxf(pitch_floor, TimeControl.player_pitch()) * (1.0 + _rng.randf_range(-pitch_rand, pitch_rand))
	p.play()
	return p


## The operative's footstep (non-positional, its own voices).
func play_step(name: StringName, volume_db: float, pitch_rand: float = 0.06) -> void:
	if _play_pool(_voices_step, _next_step, name, volume_db, pitch_rand):
		_next_step = (_next_step + 1) % _voices_step.size()


## Physical controls sound the same in a paused terminal, slow wheel or title.
func play_menu(name: StringName, volume_db: float = -8.0, pitch_rand: float = 0.02) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = _play_pool(_voices_menu, _next_menu, name, volume_db, pitch_rand, 1.0)
	if p:
		_next_menu = (_next_menu + 1) % _voices_menu.size()
	return p


## Non-positional sound (own gun, reload, confirms). Returns the voice used.
func play_ui(name: StringName, volume_db: float = 0.0, pitch_rand: float = 0.03) -> AudioStreamPlayer:
	if name == &"wheel_tick" or name == &"wheel_open":
		return play_menu(name, volume_db, pitch_rand)
	# A hit-stop at impact shouldn't stretch a quarter-second confirm to a
	# full second. Gear and weapons still follow the player's time exactly.
	var confirm: bool = name == &"hit_marker" or name == &"headshot" or name == &"kill" or name == &"armor_hit"
	var p: AudioStreamPlayer = _play_pool(_voices2d, _next2d, name, volume_db, pitch_rand, 0.8 if confirm else 0.0)
	if p:
		_next2d = (_next2d + 1) % _voices2d.size()
	return p


## A sound in the world, or a threat (SoundMix): those have their own voices.
func play_at(name: StringName, at: Vector3, volume_db: float = 0.0, pitch_rand: float = 0.06) -> void:
	var rank: SoundMix.Rank = MIX.rank(name)
	if rank == SoundMix.Rank.THREAT:
		play_threat(next_take(name), at, volume_db, pitch_rand)
		return
	var ear: Vector3 = _ear(at)
	var far: float = at.distance_to(ear)
	var heard: float = SoundMix.heard_db(volume_db, far, UNIT_SIZE, MAX_DISTANCE)
	if heard < MIX.inaudible_db:
		return
	if name.ends_with("_shot"):
		if _crowd.takes(at, ear, far):
			set_process(true)
			return
		_hush_oldest(name, at, MIX.voices_per_gun if far < MIX.guns_near else MIX.voices_per_far_gun, true)
	else:
		_hush_oldest(name, at, MIX.voices_per_bank, false)
	_play_world(name, next_take(name), rank, at, volume_db, heard, pitch_rand)


## A recording that isn't in a bank (a man's own roar).
func play_clip_at(stream: AudioStream, at: Vector3, volume_db: float = 0.0, pitch_rand: float = 0.06) -> void:
	_play_world(&"", stream, SoundMix.Rank.LANDED, at, volume_db, volume_db, pitch_rand)


func _play_world(name: StringName, stream: AudioStream, rank: SoundMix.Rank, at: Vector3, volume_db: float,
		heard: float, pitch_rand: float) -> void:
	if stream == null:
		return
	var voice: int = _free_voice(_next3d)
	if voice < 0:
		voice = _least_voice()
		if MIX.rank(_playing3d[voice]) > rank:
			return  # Everything playing matters more.
	_voices3d[voice].bus = &"Guns" if MIX.echoes(name) else &"World"
	_play_3d(_voices3d[voice], stream, at, volume_db, pitch_rand)
	_playing3d[voice] = name
	_heard3d[voice] = heard
	_next3d = (voice + 1) % VOICES_3D
	var free: int = _free_voice(_next3d)
	if free >= 0:
		_next3d = free


func _play_3d(p: AudioStreamPlayer3D, stream: AudioStream, at: Vector3, volume_db: float, pitch_rand: float) -> void:
	p.global_position = at
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = _pitch(pitch_rand)
	p.play()


## Something about to hurt the operative: its own voice, and room to be heard in.
func play_threat(stream: AudioStream, at: Vector3, volume_db: float = 0.0, pitch_rand: float = 0.06) -> void:
	if stream == null:
		return
	var best: AudioStreamPlayer3D = _voices_threat[0]
	for p: AudioStreamPlayer3D in _voices_threat:
		if not p.playing:
			best = p
			break
		if p.get_playback_position() / p.stream.get_length() > best.get_playback_position() / best.stream.get_length():
			best = p
	_play_3d(best, stream, at, volume_db, pitch_rand)
	make_room(at, stream.get_length() / best.pitch_scale)


## The world and the score step back for something at `at` the operative has
## to hear, for as long as it lasts (`seconds`, up to SoundMix.threat_hold).
func make_room(at: Vector3, seconds: float) -> void:
	if at.distance_to(_ear(at)) > MAX_DISTANCE:
		return
	var hold: float = minf(seconds, MIX.threat_hold)
	_duck(_world_duck, MIX.threat_ducks_world_db, hold)
	_duck(_ambience_duck, MIX.threat_ducks_world_db, hold)
	_duck(_music_duck, MIX.threat_ducks_music_db, hold)


## Reserve before choosing a take or posting a subtitle. All squads share
## these slots, including men who cry out directly when they catch fire.
## An attack warning or a boss cue can interrupt the ordinary crowd.
func claim_voice(mouth: AudioStreamPlayer3D, situation: StringName, cry: bool = false) -> bool:
	if not is_instance_valid(mouth) or not mouth.is_inside_tree():
		return false
	var at: Vector3 = mouth.global_position
	var distance: float = at.distance_to(_ear(at))
	var band: int = 0 if distance < MIX.voice_ranges.x else (1 if distance < MIX.voice_ranges.y else 2)
	var urgent: bool = String(situation) in MIX.threat_lines or String(situation).begins_with("boss_")
	var now: float = TimeControl.now_ms() * 0.001
	var used: int = 0
	var replace: VoiceToken
	for i: int in range(_tokens.size() - 1, -1, -1):
		var t: VoiceToken = _tokens[i]
		if not is_instance_valid(t.mouth) or not t.mouth.is_inside_tree() or (
				now >= t.until and not t.mouth.playing and t.mouth not in _waiting):
			_tokens.remove_at(i)
		elif t.mouth == mouth:
			# A wound or death can cut his own sentence short.
			if not cry and not urgent:
				return false
			t.until = now + MIX.voice_intervals[t.band]
			t.urgent = urgent
			return true
		elif t.band == band:
			used += 1
			if not t.urgent:
				replace = t
	if used >= MIX.voice_tokens[band]:
		if not urgent or replace == null:
			return false
		cut_voice(replace.mouth)
		_tokens.erase(replace)
	var token: VoiceToken = VoiceToken.new()
	token.urgent = urgent
	token.mouth = mouth
	token.band = band
	token.until = now + MIX.voice_intervals[band]
	_tokens.append(token)
	return true


## A man opens his mouth: `mouth` has its recording and level set. Not at all if
## he's too far to hear or enough others are at it. Setting up the decoder of a
## compressed clip is the dearest part of a sound, and a hit makes several men
## cry out at once: one starts a frame, the rest wait their turn.
func voice(mouth: AudioStreamPlayer3D) -> void:
	mouth.stop()
	_waiting.erase(mouth)
	if mouth.stream == null or not _may_speak(mouth):
		return
	if _voice_frame == Engine.get_process_frames():
		_waiting.append(mouth)
		set_process(true)
	else:
		_open_mouth(mouth)


## He stops, or never gets to start.
func cut_voice(mouth: AudioStreamPlayer3D) -> void:
	mouth.stop()
	_waiting.erase(mouth)


func _open_mouth(mouth: AudioStreamPlayer3D) -> void:
	_voice_frame = Engine.get_process_frames()
	mouth.play()
	_talking.append(mouth)


func _next_mouth() -> void:
	while not _waiting.is_empty():
		var there: bool = is_instance_valid(_waiting[0]) and _waiting[0].is_inside_tree()
		if there:
			_open_mouth(_waiting[0])
		_waiting.remove_at(0)
		if there:
			return


func _may_speak(mouth: AudioStreamPlayer3D) -> bool:
	var loud: float = _mouth_db(mouth)
	if loud < MIX.mouth_floor_db:
		return false
	# Queued voices count immediately, even in a single-frame explosion.
	var others: int = 0
	var quietest: AudioStreamPlayer3D = null
	for pool: Array[AudioStreamPlayer3D] in [_talking, _waiting]:
		for i: int in range(pool.size() - 1, -1, -1):
			var other: AudioStreamPlayer3D = pool[i]
			if not is_instance_valid(other) or not other.is_inside_tree() or (is_same(pool, _talking) and not other.playing):
				pool.remove_at(i)
				continue
			others += 1
			var db: float = _mouth_db(other)
			if db < loud:
				loud = db
				quietest = other
	if others < MIX.mouths:
		return true
	if quietest == null:
		return false
	cut_voice(quietest)
	return true


func _mouth_db(mouth: AudioStreamPlayer3D) -> float:
	var at: Vector3 = mouth.global_position
	return SoundMix.heard_db(mouth.volume_db, at.distance_to(_ear(at)), mouth.unit_size, mouth.max_distance)


## A man said `situation` out loud: a warning gets room, a shout a little.
func line_spoken(situation: StringName, at: Vector3, seconds: float) -> void:
	if String(situation) in MIX.threat_lines:
		make_room(at, seconds)


func _on_callout(_speaker: String, _text: String, at: Vector3, _seconds: float, _cantonese: bool) -> void:
	if at.distance_squared_to(_ear(at)) < MIX.shout_range * MIX.shout_range:
		_duck(_music_duck, MIX.shout_ducks_music_db, MIX.shout_hold)


## Where the sound is heard from; `at` itself when there's no camera.
func _ear(at: Vector3) -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera.global_position if camera else at


## A world voice that's doing nothing, looking on from `from`; -1 if there's none.
func _free_voice(from: int) -> int:
	for i: int in VOICES_3D:
		var k: int = (from + i) % VOICES_3D
		if not _voices3d[k].playing:
			return k
	return -1


## The voice to take when all are busy: lowest rank first, then the one that
## is quietest and nearest its end.
func _least_voice() -> int:
	var best: int = 0
	var least: float = INF
	for i: int in VOICES_3D:
		var p: AudioStreamPlayer3D = _voices3d[i]
		var gone: float = p.get_playback_position() / maxf(p.stream.get_length(), 0.01)
		var worth: float = MIX.rank(_playing3d[i]) \
				+ 0.5 * clampf(inverse_lerp(MIX.inaudible_db, 3.0, _heard3d[i]), 0.0, 1.0) \
				+ 0.49 * (1.0 - clampf(gone, 0.0, 1.0))
		if worth < least:
			least = worth
			best = i
	return best


## A bank already holding `most` voices gives up its oldest; a gun counts only
## its own (`one_place`). The end of a sound is lost under the start of the next.
func _hush_oldest(name: StringName, at: Vector3, most: int, one_place: bool) -> void:
	var held: int = 0
	var oldest: AudioStreamPlayer3D = null
	var gone: float = -1.0
	for i: int in VOICES_3D:
		var p: AudioStreamPlayer3D = _voices3d[i]
		if _playing3d[i] != name or not p.playing:
			continue
		if one_place and p.global_position.distance_squared_to(at) > GunCrowd.SAME_GUN * GunCrowd.SAME_GUN:
			continue
		held += 1
		if p.get_playback_position() > gone:
			gone = p.get_playback_position()
			oldest = p
	if held >= most:
		oldest.stop()


## A spent case landing near the player: a soft tick, rate-limited.
func play_casing(bank_name: StringName, at: Vector3) -> void:
	var now: float = TimeControl.now_ms() * 0.001
	if now - _last_casing < CASING_GAP:
		return
	_last_casing = now
	play_at(bank_name, at, -20.0, 0.08)


## Muffles everything (time dilation): 0 = clear, 1 = cut off at `cutoff_hz`.
func set_muffle(amount: float, cutoff_hz: float = 2400.0) -> void:
	var bus: int = AudioServer.get_bus_index(&"Master")
	if _muffle == null:
		_muffle = AudioEffectLowPassFilter.new()
		_muffle.resonance = 0.6
		AudioServer.add_bus_effect(bus, _muffle, 0)  # Keep the output limiter last.
	var idx: int = -1
	for i: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) == _muffle:
			idx = i
	var a: float = clampf(amount, 0.0, 1.0)
	_muffle.cutoff_hz = lerpf(20000.0, cutoff_hz, sqrt(a))
	if idx >= 0:
		AudioServer.set_bus_effect_enabled(bus, idx, a > 0.001)


## Stunned hearing after a blast close by (Explosion.grenade): every sound but
## the ring is muffled by `amount` (0..1), easing back over CONCUSS_TIME of
## real time; above a quarter, a ring in the ears.
const CONCUSS_TIME: float = 2.6
var _concuss: float = 0.0
var _concuss_filters: Array[AudioEffectLowPassFilter] = []
var _ring: AudioStreamPlayer


func concuss(amount: float) -> void:
	var a: float = clampf(amount, 0.0, 1.0)
	if _concuss_filters.is_empty():
		for bus_name: StringName in [&"SFX", &"Tail"]:
			var bus: int = AudioServer.get_bus_index(bus_name)
			if bus < 0:
				continue
			var f: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
			f.resonance = 0.5
			f.cutoff_hz = 20000.0
			AudioServer.add_bus_effect(bus, f)
			_concuss_filters.append(f)
		_ring = AudioStreamPlayer.new()
		_ring.bus = &"DirectSFX"
		add_child(_ring)
	if a > 0.25:
		var streams: Array = bank(&"ear_ring")
		if not streams.is_empty() and (not _ring.playing or a > _concuss + 0.2):
			_ring.stream = streams[_rng.randi() % streams.size()]
			_ring.volume_db = lerpf(-26.0, -9.0, a)
			_ring.play()
	_concuss = maxf(_concuss, a)
	_apply_concuss()
	set_process(true)


## How stunned the hearing is now (0..1).
func concussion() -> float:
	return _concuss


## Runs only while something is fading: a blast, a duck or the crowd's bed.
func _process(delta: float) -> void:
	var real: float = TimeControl.real_delta(delta)
	_next_mouth()
	var busy: bool = _crowd.step(delta) or not _waiting.is_empty()
	var world: bool = _world_duck.step(real, MIX.duck_attack, MIX.duck_release)
	var ambience: bool = _ambience_duck.step(real, MIX.duck_attack, MIX.duck_release)
	var music: bool = _music_duck.step(real, MIX.duck_attack, MIX.duck_release)
	var walking: bool = _echo.step(real)
	if not is_equal_approx(_outside_db, _echo.space.outside_db):
		_outside_db = move_toward(_outside_db, _echo.space.outside_db, MIX.roof_db_per_s * real)
		walking = true
	_apply_ducks()
	if _concuss > 0.0:
		_concuss = maxf(0.0, _concuss - real / CONCUSS_TIME)
		_apply_concuss()
	set_process(busy or world or ambience or music or walking or _concuss > 0.0)


func _duck(duck: SoundDuck, db: float, hold: float) -> void:
	duck.push(db, hold)
	set_process(true)


## The parts of the table that sit on a bus.
func apply_mix() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Threat"), MIX.threat_lift_db)


## How far the score steps back right now for a threat or a shout (MusicDirector).
func music_duck_db() -> float:
	return _music_duck.db


## Making room is done on buses inside SFX and DirectSFX, so the volume
## setting is never written over.
func _apply_ducks() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"World"), _world_duck.db)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Guns"), _world_duck.db)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Ambience"), _ambience_duck.db + _outside_db)


func _apply_concuss() -> void:
	for f: AudioEffectLowPassFilter in _concuss_filters:
		f.cutoff_hz = lerpf(20000.0, 450.0, pow(_concuss, 0.6))
	for bus_name: StringName in [&"SFX", &"Tail"]:
		var bus: int = AudioServer.get_bus_index(bus_name)
		for i: int in AudioServer.get_bus_effect_count(bus):
			var fx: AudioEffect = AudioServer.get_bus_effect(bus, i)
			# Only the low-pass filters (a typed-array lookup of the reverb errors).
			var lp: AudioEffectLowPassFilter = fx as AudioEffectLowPassFilter
			if lp and lp in _concuss_filters:
				AudioServer.set_bus_effect_enabled(bus, i, _concuss > 0.001)


## Rate limit for dying voices: a shotgun blast into a crowd shouldn't stack
## five screams. Returns true (and takes the slot) if one may play now.
func claim_death_voice() -> bool:
	var now: float = TimeControl.now_ms() * 0.001
	_death_voices = _death_voices.filter(func(t: float) -> bool: return now - t < DEATH_VOICE_WINDOW)
	if _death_voices.size() >= DEATH_VOICE_MAX:
		return false
	_death_voices.append(now)
	return true


## Pitch for a sound in the world: follows slow motion, plus a random spread.
func world_pitch(rand: float) -> float:
	return _pitch(rand)


func _pitch(rand: float) -> float:
	return clampf(Engine.time_scale, 0.25, 1.0) * (1.0 + _rng.randf_range(-rand, rand))


func _on_hit(hit: BallisticHit) -> void:
	if hit.weapon.arrow:
		return  # an arrow lands with its own sounds (ArrowFlight)
	var vol: float = linear_to_db(clampf(hit.energy_in / maxf(hit.weapon.muzzle_energy(), 1.0), 0.15, 1.0))
	if hit.weapon.embers and _rng.randf() > 0.3:
		return  # 14 embers landing together: a few ticks are enough under the roar
	var sound: StringName = &"impact_" + String(hit.surface.impact_sound)
	if hit.surface.id == &"armor_plate":
		sound = &"impact_metal"  # Damped against its wearer, unlike a suspended range target.
	elif not hit.surface.is_flesh:
		sound = impact_bank(hit.surface, hit.point)
	if hit.weapon.pellets > 1:
		# Eight or more simultaneous copies of one impact used to drive
		# the master limiter and evict gunfire from the 3D pool. Keep
		# separate surfaces and delayed contacts audible in slow motion.
		var tick: int = Engine.get_physics_frames()
		if tick != _pellet_tick:
			_pellet_banks.clear()
			_pellet_tick = tick
		if not _pellet_banks.has(hit.volley_id):
			_pellet_banks[hit.volley_id] = []
		var contacts: Array = _pellet_banks[hit.volley_id]
		if sound in contacts:
			return
		contacts.append(sound)
		vol -= 2.0
	if hit.weapon.gore_style == &"rail" and hit.surface.is_flesh and hit.result == BallisticHit.Result.PENETRATED:
		sound = &"rail_punch"
		vol -= 6.0  # Several pass-throughs can land under one muzzle crack.
	elif hit.weapon.shard and hit.surface.is_flesh:
		sound = &"splinter_cut"
		vol -= 3.0
	if sound == &"impact_steel" and _rings(hit.point):
		sound = &"impact_steel_ring"
	play_at(sound, hit.point, vol)
	# A glancing round: the surface's own impact plus a short whine (not the
	# range's steel ping, which every grazing street hit used to play).
	if hit.result == BallisticHit.Result.RICOCHET:
		var now: float = TimeControl.now_ms() * 0.001
		if now - _last_ricochet > RICOCHET_GAP and _rng.randf() < RICOCHET_AUDIBLE:
			_last_ricochet = now
			play_at(&"ricochet", hit.point, vol - 4.0, 0.1)


## What a round into `surface` sounds like there: standing water covers what's
## under it, and bare concrete is wet in the rain and marble in the lobby.
func impact_bank(surface: SurfaceMaterial, at: Vector3) -> StringName:
	if map:
		if map.wet_at(at):
			return &"impact_water"
		if surface.impact_sound == &"concrete":
			return StringName("impact_" + map.space_at(at).concrete)
	return StringName("impact_" + surface.impact_sound)


## The first round into a quiet plate sets it ringing.
func _rings(at: Vector3) -> bool:
	var now: float = Time.get_ticks_msec() * 0.001
	_ringing = _ringing.filter(func(r: Vector4) -> bool: return now - r.w < MIX.ring_gap)
	for r: Vector4 in _ringing:
		if at.distance_to(Vector3(r.x, r.y, r.z)) < MIX.ring_radius:
			return false
	_ringing.append(Vector4(at.x, at.y, at.z, now))
	return true


func _on_target_hit(kind: StringName, hit: BallisticHit) -> void:
	if not is_instance_valid(hit.shooter) or not hit.shooter.is_in_group(&"player"):
		return
	if hit.volley_id == 0:
		_play_confirm(kind)
		return
	# A single frame can report a hit, a headshot and a kill from the
	# same shell. Decide once at the end of the physics step, before mix.
	if _pending_confirms.is_empty():
		_flush_confirms.call_deferred()
	var previous: StringName = _pending_confirms.get(hit.volley_id, &"")
	if previous == &"" or CONFIRM_PRIORITY.get(kind, 0) > CONFIRM_PRIORITY.get(previous, 0):
		_pending_confirms[hit.volley_id] = kind


func _flush_confirms() -> void:
	for volley: int in _pending_confirms:
		var kind: StringName = _pending_confirms[volley]
		var rank: int = CONFIRM_PRIORITY.get(kind, 0)
		if volley != _confirm_volley or rank > _confirm_rank:
			_confirm_volley = volley
			_confirm_rank = rank
			_play_confirm(kind)
	_pending_confirms.clear()


func _play_confirm(kind: StringName) -> void:
	match kind:
		&"headshot":
			play_ui(&"headshot", -2.0, 0.02)
		&"kill":
			play_ui(&"kill", -2.0, 0.02)
		&"armor":
			play_ui(&"armor_hit", -4.0, 0.03)
		_:
			play_ui(&"hit_marker", -6.0, 0.05)


const BUS_LEVEL_DB: Array[float] = [-80.0, -12.0, -6.0, 0.0]


func _apply_bus_volumes() -> void:
	# The shell-shock ring, ambience and augment loops used to feed Master
	# directly. Keep them outside the blast filters, but obey the SFX setting.
	var level: int = clampi(Settings.effects_level, 0, 3)
	for bus_name: StringName in [&"SFX", &"Tail", &"DirectSFX"]:
		var idx: int = AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			AudioServer.set_bus_mute(idx, level == 0)
			AudioServer.set_bus_volume_db(idx, BUS_LEVEL_DB[level])
	var v_idx: int = AudioServer.get_bus_index(&"Voice")
	if v_idx >= 0:
		var vl: int = clampi(Settings.voice_level, 0, 3)
		AudioServer.set_bus_mute(v_idx, vl == 0)
		AudioServer.set_bus_volume_db(v_idx, BUS_LEVEL_DB[vl])
	var r_idx: int = AudioServer.get_bus_index(&"Radio")
	if r_idx >= 0:
		var rl: int = clampi(Settings.radio_level, 0, 3)
		AudioServer.set_bus_mute(r_idx, rl == 0)
		AudioServer.set_bus_volume_db(r_idx, BUS_LEVEL_DB[rl])


func _make_buses() -> void:
	# A close rail shot can sum the crack, multiple impacts, kill confirm,
	# voice and reflections across different buses on the same frame.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Master"), limiter)
	for bus_name: StringName in [&"SFX", &"Tail", &"DirectSFX", &"Voice", &"Radio"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")
	# The world and the threats in it are muffled by a blast like the rest of
	# SFX, and rain and machines aren't, like the rest of DirectSFX. Guns that
	# go off in the world go through the echo, like the operative's.
	var inside: Dictionary[StringName, StringName] = {&"World": &"SFX", &"Threat": &"SFX",
			&"Guns": &"Tail", &"Ambience": &"DirectSFX"}
	for part: StringName in inside:
		if AudioServer.get_bus_index(part) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, part)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, inside[part])
	_echo.setup(&"Tail")
