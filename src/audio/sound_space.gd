class_name SoundSpace
extends Resource
## How one kind of place sounds (docs/design.md §4.14): what it gives back when
## a gun goes off in it, and what its bare floor and walls are made of.

@export var id: StringName = &"street"

@export_group("Echo")
## 0 a cupboard .. 1 a hall: how long the echo hangs.
@export_range(0.0, 1.0) var room_size: float = 0.4
## 0 marble .. 1 leaves: how fast the top of the echo dies.
@export_range(0.0, 1.0) var damping: float = 0.5
## Time between two answers of `flutter`: about 6 ms a metre to the wall and back.
## Without flutter it isn't heard.
@export_range(1.0, 400.0) var predelay_msec: float = 20.0
@export_range(0.0, 1.0) var spread: float = 1.0
## Cuts the bottom of the echo (small bright places).
@export_range(0.0, 1.0) var hipass: float = 0.0
## How much of each reflection comes back again, once every `predelay_msec`:
## the slap between two close walls, or a second answer from across a valley.
@export_range(0.0, 0.9) var flutter: float = 0.0
## Gunfire and blasts sent into the place, yours and theirs (dB).
@export_range(-40.0, 12.0) var echo_db: float = -8.0
## The gun's own recorded decay, made outdoors: less of it under a roof (dB).
@export_range(-40.0, 6.0) var tail_db: float = -8.0

@export_group("Around you")
## Rain, harbour and birds under this roof (dB).
@export_range(-40.0, 6.0) var outside_db: float = 0.0
## Impact bank for bare concrete here: `concrete`, `concrete_wet` in the rain, `tile` for marble.
@export var concrete: StringName = &"concrete"
