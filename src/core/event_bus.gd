extends Node
## The one combat event bus (CLAUDE.md §9.2). Systems emit here instead of
## holding references to each other. Autoloaded as EventBus.

@warning_ignore("unused_signal")
signal damage_applied(info: DamageInfo, victim: Node)
@warning_ignore("unused_signal")
signal shot_fired(shooter: Node, origin: Vector3, direction: Vector3)
## A loud explosion or blast (drone warhead, grenade, flamer can rupture): alerts
## enemies to the blast origin without breaking a remote player's personal cloak.
@warning_ignore("unused_signal")
signal blast_heard(source: Node, at: Vector3, loudness: float)
## Open fire somewhere (an ember, a splash of plasma, a blast): lights unlit fuel within `radius`.
@warning_ignore("unused_signal")
signal heat(at: Vector3, radius: float)
@warning_ignore("unused_signal")
signal killed(victim: Node, info: DamageInfo)
@warning_ignore("unused_signal")
signal benchmark_requested(duration_sec: float)
@warning_ignore("unused_signal")
signal benchmark_finished(result: Dictionary)
## Pause menu → Map cost test: times the map with each effect switched off.
@warning_ignore("unused_signal")
signal feature_sweep_requested
## Every bullet contact (ballistics.gd): effects, sound, stats and targets listen.
@warning_ignore("unused_signal")
signal ballistic_hit(hit: BallisticHit)
## A target reports what a hit did to it (hit markers, stats).
## kind: &"hit", &"headshot", &"kill", &"armor"
@warning_ignore("unused_signal")
signal target_hit(kind: StringName, hit: BallisticHit)
## An enemy shouts (subtitles): speaker callsign, line in English, where, how
## long the clip runs, and whether he said it in Cantonese.
@warning_ignore("unused_signal")
signal callout(speaker: String, text: String, at: Vector3, seconds: float, cantonese: bool)
## The player was hit: damage after armour, direction it came from (world).
@warning_ignore("unused_signal")
signal player_damaged(amount: float, from_dir: Vector3)
@warning_ignore("unused_signal")
signal player_died
## Wave mode: wave number, enemies left (-1 = between waves).
@warning_ignore("unused_signal")
signal wave_changed(wave: int, left: int)
## The player slid into a living enemy and shoved him (m/s given to him).
@warning_ignore("unused_signal")
signal slide_impact(enemy: Node, push: float)
## The player dropkicked a living enemy in midair (m/s launch shove given to him).
@warning_ignore("unused_signal")
signal dropkick_impact(enemy: Node, push: float)
## The Clinch (docs/design.md §5.7c): a move out of the grip (&"grab",
## &"collar_check", &"throw", &"smash", &"sling", &"overcharge", &"alley_oop", &"spike",
## &"launch" (A, off his back), &"grenade", ...),
## and a kill out of it (the HUD's hitmarker, Survival's future stats).
@warning_ignore("unused_signal")
signal clinch_move(target: Node, move: StringName)
@warning_ignore("unused_signal")
signal clinch_kill(target: Node, move: StringName)
## Pause menu: start or stop wave mode.
@warning_ignore("unused_signal")
signal wave_mode_requested
## A musical moment (MusicDirector plays sting_<cue>): &"supply_drop",
## &"mk3", &"boss_kneel" (wave start/clear and run over come from
## wave_changed and player_died).
@warning_ignore("unused_signal")
signal music_cue(cue: StringName)
## Rolling spawns (open maps): kills so far, enemies in the fight or on their way.
@warning_ignore("unused_signal")
signal score_changed(kills: int, hostiles: int)
## An enemy weapon was caught out of midair (Snatch, docs/design.md §5.7d).
@warning_ignore("unused_signal")
signal weapon_snatched(weapon_id: StringName, weapon_name: String)
## Confirmed Shrike kills, separate from other explosions.
@warning_ignore("unused_signal")
signal drone_detonated(kills: int)
## A snatched first-person melee weapon hit a target (Fire Axe / Cleaver).
## style: &"light", &"power", &"embed", &"wrench", &"throw".
@warning_ignore("unused_signal")
signal melee_weapon_hit(victim: Node, style: StringName, lethal: bool)

