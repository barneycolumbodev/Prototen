class_name JungleLookConfig
extends Resource
## Red Teak's own look values (the sky, fog and sun are in its
## NightAtmosphereConfig, data/levels/jungle_day.tres): how bright each kind
## of mesh comes out of its bake, the leaves' light and wind, the water and
## the vista. data/levels/jungle_look.tres.

@export_group("Bake gains")
## Lightmap gain for the buildings, props and trunks.
@export var world_gain: float = 1.0
## Lightmap gain for the ground.
@export var terrain_gain: float = 1.0
## Gain on the leaves' baked vertex light.
@export var foliage_gain: float = 1.35
## Shadow lift: raises the darkest baked light (inside the longhouse, under
## the canopy) so the fight stays readable, barely touching sunlit surfaces.
@export var world_shadow_lift: float = 0.3
@export var terrain_shadow_lift: float = 0.2
@export var foliage_shadow_lift: float = 0.2

@export_group("Leaves")
## Light colours the leaves move between: sky-lit shade to full sun.
@export var sun_color: Color = Color(1.0, 0.93, 0.78)
@export var sky_color: Color = Color(0.66, 0.78, 0.95)
## How far the leaves sway (m at the tips).
@export var wind_strength: float = 0.12
## Cards thin out between these distances (m): trees and undergrowth...
@export var foliage_fade_start: float = 600.0
@export var foliage_fade_end: float = 800.0
## ...and grass clumps.
@export var grass_fade_start: float = 26.0
@export var grass_fade_end: float = 38.0
## The part of the grass distances that's left on a phone that got hot.
@export var grass_when_hot: float = 0.6

@export_group("Water")
## The mud under the paddy water, and the sky's tint on it.
@export var water_mud: Color = Color(0.06, 0.055, 0.035)
@export var water_shade: Color = Color(0.45, 0.55, 0.62)
## The sky the water mirrors (horizon, overhead) and how strongly (× Fresnel).
@export var water_sky_horizon: Color = Color(0.62, 0.7, 0.76)
@export var water_sky_zenith: Color = Color(0.2, 0.36, 0.66)
@export var water_reflect: float = 0.75
## Shallow, silty pools in the road and footpaths.
@export var puddle_reflect: float = 0.65

@export_group("Vista")
## Sun and sky light on the hills, the valley and the karst towers.
@export var far_sun: float = 1.15
@export var far_sky: float = 0.42
