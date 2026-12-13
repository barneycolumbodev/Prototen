# Glock 22 Nanite Overdrive — Akimbo

**Implementation brief for a future change.** The playable Glock still has **Burst Control**. When Akimbo ships, it should take that perk's place and keep its spread benefit.

## What the player should feel

Hit the white core during a reload. As the reload finishes, the support hand draws a second Glock into view. Now both pistols fire together. Hold LT to bring them closer and steady the pair while keeping a clear view between them, like aiming the SPAS-12.

| Input | In Akimbo |
| --- | --- |
| Tap RT | Both pistols fire on the same simulation tick. |
| Hold RT | Repeat synchronized pairs at the Glock's existing automatic cadence. |
| Hold LT | Bring both hands up and inward, tighten the view and keep a visible aiming ring. RT still fires both pistols. |
| Release LT | Return to the wider hip stance with both pistols drawn. |

Keep the existing action bindings for controller and keyboard. The player never needs a separate trigger for the second pistol.

## Implementation order

1. **Activate on reload completion.** Use the existing perfect reload result in [GunMechanism](../src/weapons/gun_mechanism.gd). The white hit can flash the usual Nanite Overdrive banner immediately. Draw the second pistol when the reload completes and the slot has powered rounds. Ordinary, fast, missed and cancelled attempts must never grant Akimbo.
2. **Keep Burst Control's spread benefit.** The [Glock resource](../data/weapons/glock22.tres) already sets `overdrive_bloom = 0.65`. Apply that once per paired firing event for 35% less spread growth. Give each projectile its own sample from the same cone. Keep base accuracy, damage per projectile and the trigger interval unchanged for the first playtest.
3. **Give the second pistol a real draw.** In [PlayerWeapon](../src/weapons/player_weapon.gd) and [ViewmodelRig](../src/player/viewmodel_rig.gd), reuse the Glock model with a left-hand grip. Hide the original supporting pose while the left hand is occupied. Animate both slides, flashes and recoils together. Mix a single paired report and rumble so neither clips. Keep the centre of the screen readable through the recoil.
4. **Keep LT useful.** Use the [SPAS-12](../data/weapons/spas12.tres) as the reference for a modest zoom and a reticle that stays visible while aiming. In the [HUD](../src/ui/hud.gd), shrink the ring to match actual aimed spread. Keep both pistols below the aim point. Restore the normal Glock sights when the stance ends.
5. **Keep ownership on the Glock slot.** Snapshot the powered state and the number of rounds spent before dispatching the shot. Emit one trigger event and send both trajectories through [Ballistics](../src/weapons/ballistics.gd) with a shared volley ID. Each projectile can hit independently. Put any new tuning in [WeaponData](../src/weapons/weapon_data.gd) and the Glock resource. Leave shared reload timing alone.

## Proposed ammo and balance rules

Start with **one shared ammo count**. This is a playtest choice. It makes paired fire a trade between immediate output and time before the next reload.

- Spend two loaded rounds and two powered rounds per pair. A 22-round load gives 11 pairs. A tactical 22 + 1 gives 11 pairs and one final single shot from the right hand. With one round left, show only the right pistol as ready.
- If a powered feed adds ordinary rounds, spend any last powered round singly. Resume normal single-pistol fire on the remaining ordinary rounds. Never borrow from reserve mid-shot or grant free ammunition in Survival.
- Holstering hides the second model and preserves the slot's remaining powered rounds. Replacing the load clears the old perk. Only another completed perfect reload renews it.
- When the Clinch or an augment needs the other hand, hide the second pistol. If the player can still fire one-handed, spend one round per shot. Restore the pair when both hands are free and at least two powered rounds remain. Clear stale models on disarm, loadout replacement and respawn.

## Acceptance checks

- Extend [the Glock scene tests](../tests/scene/test_glock22.gd) and [active reload tests](../tests/unit/test_active_reload.gd). Check perfect versus fast, missed and interrupted reloads, a held trigger, odd loads, an empty reserve, powered feeds and switching mid-load.
- Confirm that a single paired event produces two projectile paths, two rounds spent and one bloom increment. Verify the final single shot and the transition back to the normal stance.
- On a controller, alternate hip fire and LT while moving. Check the aiming ring, both hands during a Clinch, and the return to one pistol. Check frame pacing, audio and rumble on the target phone.
- Compare short bursts and a full hold in Survival. If the shared load empties too quickly to enjoy the stance, revisit the ammo model first. Preserve simultaneous fire, LT aiming and the spread perk.
