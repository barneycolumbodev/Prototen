class_name SoundMix
extends Resource
## Who is heard, and when (docs/design.md §4.14b). Values: data/audio/mix.tres,
## read by Sfx.

## Lowest first. When every voice is busy, the lowest rank gives way.
enum Rank { WORLD, LANDED, THREAT }

@export_group("Who comes first")
## Banks by rank: a name covers every bank that starts with it, the longest
## match wins, and anything not named is WORLD. Threats have their own voices.
@export var threats: PackedStringArray = PackedStringArray()
@export var landed: PackedStringArray = PackedStringArray()
## What a man shouts just before it hurts (VoiceLines situations).
@export var threat_lines: PackedStringArray = PackedStringArray()

@export_group("Echo")
## Banks the place answers, besides every gun's `_shot`: what's loud enough to
## come back off a wall. By the start of the name, like the ranks.
@export var loud: PackedStringArray = PackedStringArray()
## How fast rain and machines fade as a roof comes over you (dB a second).
@export_range(1.0, 100.0) var roof_db_per_s: float = 20.0

@export_group("Making room")
## dB every threat is turned up by.
@export_range(0.0, 12.0) var threat_lift_db: float = 4.0
## dB the rest of the world drops while a threat sounds.
@export_range(-24.0, 0.0) var threat_ducks_world_db: float = -5.0
## dB the music drops while a threat sounds (a boss winding up, a round coming in).
@export_range(-24.0, 0.0) var threat_ducks_music_db: float = -7.0
## The room is held this long at most (s): the tell is at the front of the sound.
@export_range(0.05, 4.0) var threat_hold: float = 0.9
## dB rain, harbour and machines drop when you fire.
@export_range(-24.0, 0.0) var gun_ducks_ambience_db: float = -8.0
@export_range(0.0, 2.0) var gun_hold: float = 0.12
## dB the music drops while a man shouts, and for how long.
@export_range(-24.0, 0.0) var shout_ducks_music_db: float = -3.0
@export_range(0.0, 4.0) var shout_hold: float = 0.9
## A shout further off than this (m) isn't worth it.
@export_range(1.0, 90.0) var shout_range: float = 30.0
## Seconds to drop, and to come back.
@export_range(0.0, 1.0) var duck_attack: float = 0.03
@export_range(0.01, 4.0) var duck_release: float = 0.6

@export_group("How many at once")
## A sound that would reach the ear below this (dB) isn't played at all.
@export_range(-80.0, 0.0) var inaudible_db: float = -40.0
## Voices one man's gun may hold; his next round takes over the oldest.
@export_range(1, 8) var voices_per_gun: int = 3
## The same past `guns_near`, where the end of a report is lost anyway.
@export_range(1, 8) var voices_per_far_gun: int = 2
## Voices any other bank may hold: a burst into one wall is not ten walls.
@export_range(1, 12) var voices_per_bank: int = 3
## Men heard talking or crying out at the same time; the furthest gives way.
@export_range(1, 12) var mouths: int = 4
## A voice that would reach the ear below this (dB) stays a subtitle.
@export_range(-80.0, 0.0) var mouth_floor_db: float = -24.0

@export_group("Enemy speech")
## Metres to the listener separating nearby, middle and distant voices.
@export var voice_ranges: Vector2 = Vector2(14.0, 30.0)
## Simultaneous speakers in each band, including those waiting for a decoder.
@export var voice_tokens: Vector3i = Vector3i(2, 1, 1)
## Even a short or interrupted shout occupies its slot for this many seconds.
@export var voice_intervals: Vector3 = Vector3(0.8, 1.1, 1.5)

@export_group("A crowd of guns")
## This many of the nearest guns are always heard one by one.
@export_range(1, 16) var guns_heard: int = 2
## So is any gun nearer than this (m).
@export_range(0.0, 80.0) var guns_near: float = 12.0
## A gun counts as firing for this long after a round.
@export_range(0.05, 3.0) var gun_window: float = 0.7
## Level of the one bed the others run into, at `bed_rate` rounds a second (dB).
@export_range(-40.0, 12.0) var bed_db: float = -2.0
@export_range(1.0, 60.0) var bed_rate: float = 10.0
@export_range(0.05, 3.0) var bed_fade: float = 0.4

@export_group("Steel")
## The first round into a plate rings; more within this many seconds find it
## still ringing and only clank.
@export_range(0.0, 5.0) var ring_gap: float = 1.4
## Rounds this close together hit the same plate (m).
@export_range(0.1, 5.0) var ring_radius: float = 1.2

var _ranks: Dictionary[StringName, int] = {}
var _echoes: Dictionary[StringName, bool] = {}


func rank(bank: StringName) -> Rank:
	if not _ranks.has(bank):
		_ranks[bank] = _look_up(String(bank))
	return _ranks[bank] as Rank


func echoes(bank: StringName) -> bool:
	if not _echoes.has(bank):
		_echoes[bank] = bank.ends_with("_shot") or Array(loud).any(
				func(start: String) -> bool: return bank.begins_with(start))
	return _echoes[bank]


func _look_up(bank: String) -> int:
	var best: int = Rank.WORLD
	var length: int = 0
	var table: Dictionary[int, PackedStringArray] = {Rank.LANDED: landed, Rank.THREAT: threats}
	for r: int in table:
		for start: String in table[r]:
			if start.length() > length and bank.begins_with(start):
				best = r
				length = start.length()
	return best


## How loud a sound of `volume_db` made `far` metres away is at the ear, as
## AudioStreamPlayer3D works it out (inverse distance, then to nothing at `max_far`).
static func heard_db(volume_db: float, far: float, unit_size: float, max_far: float) -> float:
	if far >= max_far:
		return -80.0
	return minf(volume_db + linear_to_db(unit_size / maxf(far, 0.01)), 3.0) + linear_to_db(1.0 - far / max_far)
