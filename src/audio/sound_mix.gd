class_name SoundMix
extends Resource
## Who is heard, and when (docs/design.md §4.14). Values: data/audio/mix.tres,
## read by Sfx.

@export_group("Steel")
## The first round into a plate rings; more within this many seconds find it
## still ringing and only clank.
@export_range(0.0, 5.0) var ring_gap: float = 1.4
## Rounds this close together hit the same plate (m).
@export_range(0.1, 5.0) var ring_radius: float = 1.2
