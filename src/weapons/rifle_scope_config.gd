class_name RifleScopeConfig
extends Resource
## A variable-power rifle scope (docs/design.md §4.10): what its ring stops at,
## its reticle, and what the eye sees round it. Drawn by RifleScope.

@export_group("Power")
## Where the zoom ring stops, true magnification. D-pad up throws the lever to
## the next one. The first is where a new gun starts.
@export var powers: PackedFloat32Array = PackedFloat32Array()
## Seconds the lever takes from stop to stop.
@export_range(0.05, 0.6) var throw_time: float = 0.17

@export_group("Picture")
## The scope from the shooter's eye, out of focus (raw_assets/weapons/aug/
## sight_view.py): straight alpha, solid behind the glass.
@export var surround_art: Texture2D
## That picture's height, in screens (it is twice as wide): image_radius x 1.25 / 0.365,
## the proportions sight_view.py renders.
@export var art_height: float = 1.32
## How much of the light round the player its metal gives back.
@export_range(0.5, 5.0) var housing_light: float = 1.7
## Radius of the image in the eyepiece, as a share of the screen's height.
@export_range(0.2, 0.5) var image_radius: float = 0.385
## How far the scope drifts off the line as the gun sways, bobs and kicks
## (share of the screen's height per degree or metre), and its limit.
@export var drift_per_deg: float = 0.0055
@export var drift_per_kick_deg: float = 0.016
@export var drift_per_metre: float = 2.2
@export_range(0.0, 0.2) var drift_max: float = 0.05
## Recoil drives the eyepiece at the eye: growth per metre of travel.
@export var kick_growth: float = 5.0
## How fast the image blacks out from one side as the eye leaves the axis, at
## 1x; it grows with the square root of the power (the exit pupil shrinks).
@export var eye_box: float = 3.4

@export_group("Reticle")
## The reticle is the maker's drawing, in milliradians, first focal plane: it
## grows with the target. Drawn this many times its true size, because a phone
## shows the world several times smaller than an eye would see it.
@export_range(1.0, 6.0) var reticle_scale: float = 2.8
@export var etched: Color = Color(0.012, 0.012, 0.014)
@export var lit: Color = Color(1.0, 0.075, 0.035)
## Glow round the lit parts, and how much more on a man.
@export_range(0.0, 1.0) var glow: float = 0.34
@export_range(0.0, 1.0) var glow_on_target: float = 0.42

@export_group("Round the scope")
## The unmagnified world round the scope is a second, small view: its height in
## pixels, how many frames it's kept (turns of the head are carried between),
## how far out of focus (share of the screen's height) and how bright.
@export_range(90, 360) var view_height: int = 180
@export_range(1, 4) var view_every: int = 2
@export_range(0.0, 0.04) var blur: float = 0.0105
@export_range(0.2, 1.0) var brightness: float = 0.78
## Coarser models are good enough in it (pixels of error allowed).
@export_range(1.0, 16.0) var view_lod: float = 4.0


func power_at(stop: float) -> float:
	if powers.is_empty():
		return 1.0
	var i: int = clampi(floori(stop), 0, powers.size() - 1)
	var j: int = mini(i + 1, powers.size() - 1)
	# Even steps to the eye are even ratios.
	return powers[i] * pow(powers[j] / powers[i], clampf(stop - i, 0.0, 1.0))
