# Glock 22 Nanite Overdrive — Akimbo

Akimbo replaces Burst Control and retains its 35% reduction in spread growth.

## What the player should feel

Hit the white core during a reload. As the reload finishes, the support hand draws a second Glock into view. Now both pistols fire together. Hold LT to bring them closer and steady the pair while keeping a clear view between them, like aiming the SPAS-12.

| Input | In Akimbo |
| --- | --- |
| Tap RT | Both pistols fire on the same simulation tick. |
| Hold RT | Repeat synchronized pairs at the Glock's existing automatic cadence. |
| Hold LT | Bring both hands up and inward, tighten the view and keep a visible aiming ring. RT still fires both pistols. |
| Release LT | Return to the wider hip stance with both pistols drawn. |

Keep the existing action bindings for controller and keyboard. The player never needs a separate trigger for the second pistol.

## Gameplay rules

[GunMechanism](../src/weapons/gun_mechanism.gd) awards powered rounds to the Glock slot when a perfect reload completes. The banner can flash on the white hit. Ordinary, fast, missed and cancelled attempts award nothing.

Each pair spends two loaded rounds and two powered rounds. An empty reload gives 11 pairs. A tactical reload with 22 + 1 gives 11 pairs and one final right-hand shot. A powered feed can add ordinary rounds, but only powered rounds can pair. No shot draws from reserve.

[PlayerWeapon](../src/weapons/player_weapon.gd) sends both paths through [Ballistics](../src/weapons/ballistics.gd) with one volley ID. Each path samples the same spread cone independently and deals normal damage. Each trigger event adds bloom once at the [Glock resource](../data/weapons/glock22.tres) multiplier of 0.65 and plays one report and one rumble pulse.

[ViewmodelRig](../src/player/viewmodel_rig.gd) mirrors the firing grip and recoil for the left hand. The [HUD](../src/ui/hud.gd) keeps the spread ring visible while aiming. When fewer than two powered rounds remain, the regular sights return.

Holstering preserves powered rounds. A hand claim hides the second pistol and any allowed one-handed shot spends one round. The pair returns when both hands are free and at least two powered rounds remain. Replacing the load or respawning clears the perk.

## Acceptance checks

- Run [the Glock scene tests](../tests/scene/test_glock22.gd) and [active reload tests](../tests/unit/test_active_reload.gd). Check perfect versus fast, missed and interrupted reloads, a held trigger, odd loads, an empty reserve, powered feeds and switching mid-load.
- Confirm that a single paired event produces two projectile paths, two rounds spent and one bloom increment. Verify the final single shot and the transition back to the normal stance.
- On a controller, alternate hip fire and LT while moving. Check the aiming ring, both hands during a Clinch, and the return to one pistol. Check frame pacing, audio and rumble on the target phone.
- Compare short bursts and a full hold in Survival. If the shared load empties too quickly to enjoy the stance, revisit the ammo model first. Preserve simultaneous fire, LT aiming and the spread perk.
