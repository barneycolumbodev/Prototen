class_name NightAtmosphereConfig
extends Resource
## Look of a night map: exposure, fog, rain, glow, sky, water.
## data/levels/chinatown_night.tres holds the Chinatown values.

## False for an indoor map (the hotel): no moon, harbour water, skyline,
## rain or steam; reflection probes come from the map's "probe" markers.
@export var outdoor: bool = true
## Replace the city and quay with open ocean on all sides.
@export var open_sea: bool = false
## A day map (Red Teak, 2026-12-01): a sun instead of the moon (it lights
## the characters and guns; the map's own sunlight is baked), no harbour
## water, skyline, rain or steam vents. Smoke from the map's "smoke" markers.
@export var daylight: bool = false
## The sky panorama (res:// path; empty = the harbour night sky).
@export var sky_texture: String = ""
## Ambient beds played everywhere (assets/audio/sfx/amb_<name>.wav), with volumes (dB).
@export var beds: PackedStringArray = PackedStringArray(["rain", "harbour"])
@export var bed_volumes: PackedFloat32Array = PackedFloat32Array([-9.0, -12.0])

## The picture for Settings.picture 0 ("Deep"). This file's own exposure,
## contrast and fog are picture 1 ("Open"); null: always this file's.
@export var deep: PictureLook

@export_group("Exposure")
@export var exposure: float = 1.35
@export var lightmap_gain: float = 1.0
@export var emission_gain: float = 1.0
## Indirect irradiance in linear RGB. Falls off in direct pools of light.
@export var shadow_bounce: Vector3 = Vector3.ZERO
## Light on blood anywhere on this map (Gore.base_light): the lamps baked into
## the map can't reach it. Black in daylight, where the sun does.
@export var blood_light: Color = Color(0, 0, 0)
@export var ambient_color: Color = Color(0.09, 0.1, 0.15)
@export var ambient_energy: float = 1.0
@export var saturation: float = 1.08
@export var contrast: float = 1.06

## A soft light carried with the camera so the gun in your hands reads at
## night (skips the map; think of it as bounce from the wet street).
@export var viewmodel_fill_color: Color = Color(0.85, 0.82, 0.9)
@export var viewmodel_fill_energy: float = 0.5

@export_group("Sky")
## Brightness of the pre-rendered sky panorama (assets/env/sky).
@export var sky_energy: float = 1.0

@export_group("Glow")
@export var glow_intensity: float = 0.9
@export var glow_bloom: float = 0.04
@export var glow_threshold: float = 0.9

@export_group("Fog")
@export var fog_color: Color = Color(0.07, 0.075, 0.1)
@export var fog_density: float = 0.016
@export var fog_sky_affect: float = 0.35
@export var fog_height: float = 0.6
@export var fog_height_density: float = 0.12
## Haze glowing toward the sun (day maps).
@export var fog_sun_scatter: float = 0.0

@export_group("Rain")
@export var rain_amount: int = 1400
@export var rain_wetness: float = 0.85
@export var puddles: float = 0.55
@export var rain_color: Color = Color(0.62, 0.66, 0.75, 0.22)
@export var rain_speed: float = 11.0
@export var rain_wind: Vector2 = Vector2(0.8, -0.4)

@export_group("Moon")
@export var moon_color: Color = Color(0.55, 0.65, 1.0)
@export var moon_energy: float = 0.18
@export var moon_dir_deg: Vector2 = Vector2(-40.0, 150.0)

@export_group("Sun")
## Direction the sunlight travels from (pitch, yaw in degrees, like the moon);
## a day map takes it from its layout's "sun" instead when it has one.
@export var sun_color: Color = Color(1.0, 0.93, 0.8)
@export var sun_energy: float = 3.0
## Sun shadows on characters and guns (a cheap shadow-only proxy of the
## canopy and roofs casts them). Off on the low setting.
@export var sun_shadows: bool = true
@export var sun_shadow_distance: float = 30.0

@export_group("Water")
@export var water_color: Color = Color(0.008, 0.014, 0.018)
@export var water_reflect: float = 1.0
