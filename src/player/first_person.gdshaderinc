// First-person hardware is drawn in front of the world (docs/design.md §5.7e).
// FirstPersonDepth sets `held_depth` on every mesh under the player's camera;
// vertex() writes it to Z_CLIP_SCALE. 1 = ordinary depth, for the same shader
// on a body or a prop. Only the depth moves: shape and lighting stay.
instance uniform float held_depth = 1.0;

// For loose pieces that leave the gun (cases, barrel smoke): the gun's own
// depth while they're beside it, back to the world's by arm's length and a
// half. `distance_ahead` is metres in front of the eye.
float leaving_hand(float distance_ahead) {
	return mix(0.25, 1.0, smoothstep(0.9, 1.6, distance_ahead));
}
