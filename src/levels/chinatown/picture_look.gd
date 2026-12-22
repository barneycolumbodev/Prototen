class_name PictureLook
extends Resource
## The "Deep" picture of a map (Settings.picture 0): what it changes about the
## NightAtmosphereConfig it belongs to, whose own values are the "Open" one.
## The final curve is a small table per colour channel, read once per channel
## in the tone-mapping pass.

@export_group("Light")
@export var exposure: float = 1.35
@export var lightmap_gain: float = 1.0
@export var emission_gain: float = 1.0
@export var shadow_bounce: Vector3 = Vector3.ZERO
@export var ambient_energy: float = 1.0
## Multiplies the lifted shadows of a day map (JungleLookConfig).
@export var shadow_lift: float = 1.0

@export_group("Final picture")
@export var saturation: float = 1.08
## Screen value (0..1) that becomes black. Eased in, so nothing is clipped.
@export var black_point: float = 0.0
## Slope at the pivot; the ends bend back so whites and blacks keep detail.
@export var contrast: float = 1.0
@export var pivot: float = 0.36
## The map's colour contrast: dark areas lean to one, bright areas to the
## other. Only the hue matters, not how bright the colour is.
@export var shadow_tint: Color = Color(1, 1, 1)
@export var light_tint: Color = Color(1, 1, 1)
@export var tint_amount: float = 0.0

@export_group("Fog")
@export var fog_color: Color = Color(0.07, 0.075, 0.1)
## The air is clear up to here (m).
@export var fog_begin: float = 12.0
@export var fog_end: float = 120.0
@export var fog_curve: float = 1.0
## Most the fog covers, at fog_end.
@export var fog_amount: float = 0.6

const CURVE_SIZE: int = 256


## One channel (0 red, 1 green, 2 blue) of the final curve at screen value x.
func curve(x: float, channel: int) -> float:
	# A toe instead of a subtraction: black_point goes to about 0.
	var t: float = x * x / (x + black_point) * (1.0 + black_point) if x > 0.0 else 0.0
	# Contrast around the pivot, as a power curve on each side of it.
	var v: float
	if t < pivot:
		v = pivot * pow(t / pivot, contrast)
	else:
		v = 1.0 - (1.0 - pivot) * pow((1.0 - t) / (1.0 - pivot), contrast)
	if tint_amount > 0.0:
		var lean: float = lerpf(_lean(shadow_tint, channel), _lean(light_tint, channel), smoothstep(0.08, 0.72, v))
		v *= 1.0 + lean * tint_amount * (1.0 - v * v)
	return clampf(v, 0.0, 1.0)


## How far one channel of a tint is from its grey.
static func _lean(tint: Color, channel: int) -> float:
	return tint[channel] / maxf(0.01, tint.get_luminance()) - 1.0


func curve_texture() -> ImageTexture:
	var img: Image = Image.create_empty(CURVE_SIZE, 1, false, Image.FORMAT_RGBH)
	for i: int in CURVE_SIZE:
		var x: float = (i + 0.5) / CURVE_SIZE
		img.set_pixel(i, 0, Color(curve(x, 0), curve(x, 1), curve(x, 2)))
	return ImageTexture.create_from_image(img)
