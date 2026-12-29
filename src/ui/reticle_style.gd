class_name ReticleStyle
extends RefCounted
## The HUD and PSO use seaglass at rest and crimson on an enemy. The Lance
## uses crimson for its red dot on target. The Five-seveN stays green.

const SEAGLASS: Color = Color(0.47, 0.86, 0.78)
const CRIMSON: Color = Color(0.86, 0.08, 0.24)


## `enemy`: 0..1 how much the line of sight is on an enemy (eased by the caller).
static func color(enemy: float) -> Color:
	return SEAGLASS.lerp(CRIMSON, clampf(enemy, 0.0, 1.0))
