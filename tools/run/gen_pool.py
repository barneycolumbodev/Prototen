#!/usr/bin/env python3
"""Generates data/run/survival.tres: the Survival mode's tuning (docs/design.md §8).

This table is the source of truth: change a number here and rerun
  python3 tools/run/gen_pool.py
rather than editing the .tres by hand.

- POOL: every gun and part a supply drop can bring, with its tags (§8.5), weight, first wave, and for
  actives the Mk I / Mk II overrides (§8.3; Mk III is the part as built). Override values must have the
  property's type (int for ints): tests/unit/test_run_marks.gd checks every key against the part.
- DOCTRINES: the baseline characters (§8.2): starting passives, the actives they can start with, the
  tags they favour.
- ROSTER: Chinatown's enemy types for the wave director (§8.6, §8.8).
- BOSSES: who comes on each boss wave, in order (§8.7): wave 5 the first, wave 10 the second... Past the
  end of the list a boss wave is a lieutenant wave.
"""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "data", "run", "survival.tres")

W = "weapon"
P = "part"

# (kind, id, tags, weight, min_wave, boss_only, blurb, mk1, mk2)
POOL = [
    # ---------------------------------------------------------- guns
    (W, "pistol_57", ["stealth", "precision"], 1.0, 1, False, "Suppressed 5.7 mm. Quiet, precise, fast follow-ups; rounds go through one man into the next.", {}, {}),
    (W, "mp5", ["mobility", "stealth", "close"], 1.0, 1, False, "Suppressed 9 mm with a green laser: the tightest hip fire on the run, even mid-jump.", {}, {}),
    (W, "mossberg500", ["close", "heavy"], 1.0, 1, False, "Mossberg 500, a 12-gauge pump: six and one. Buck, slugs or Dragon's Breath on D-pad up.", {}, {}),
    (W, "glock22", ["close", "mobility"], 1.0, 2, False, "A switched Glock: .40 at 1,200 rpm, 22 rounds gone in a second. Climbs hard.", {}, {}),
    (W, "m14p", ["precision", "stealth"], 1.0, 2, False, "Suppressed 7.62 mm battle rifle. Heavy, controllable, kills in one or two.", {}, {}),
    (W, "mg42", ["heavy"], 0.9, 4, False, "1,200 rpm of 7.62 mm from a 150-round box. Loose from the hip, slows you down.", {}, {}),
    (W, "m32", ["heavy", "tech"], 0.8, 5, False, "Six 40 mm grenades. Lase a wall with LT and they burst over the men behind it.", {}, {}),
    (W, "rail_carbine", ["precision", "tech"], 0.7, 7, False, "A personal railgun. Any torso hit kills; the slug goes on through walls and men.", {}, {}),
    (W, "splinter", ["mobility", "tech", "close"], 0.8, 5, False, "K-40 trials carbine, a railgun cut short. 400 tungsten splinters a minute, each one a cut that doesn't close. Two in the same arm and it comes off.", {}, {}),
    (W, "governor", ["precision", "heavy"], 0.9, 3, False, "The Governor: a .45-70 lever action. Seven rounds that throw men off their feet; work the lever between shots.", {}, {}),
    (W, "aug", ["precision", "mobility"], 1.0, 2, False, "Steyr AUG: 5.56 mm bullpup with a 1.5x scope. Squeeze for single shots, pull through for automatic.", {}, {}),
    (W, "spas12", ["close", "heavy"], 1.0, 2, False, "SPAS-12, pump only: buckshot and nothing else, but more of it. Slower than the Mossberg, harder, further and tighter.", {}, {}),
    (W, "magnum44", ["precision", "close"], 1.0, 2, False, "S&W Model 629, .44 Magnum: six rounds that take heads off. It leaps in your hands; a speedloader puts six back at once.", {}, {}),
    (W, "mp40", ["precision", "close"], 1.0, 2, False, "MP40: a slower 9 mm that hits harder. Tight on the irons, loose from the hip; run dry, the bolt rides home and the reload cocks it.", {}, {}),
    (W, "slagger", ["tech", "close"], 0.8, 4, False, "SL-9 plasma pistol. Hold to charge, let go to fire: grazes set men alight, a full charge burns through them.", {}, {}),
    (W, "bolter", ["heavy", "tech"], 0.6, 6, False, "A .75 bolter: every round a rocket that bursts inside what it hits. Built for stronger arms than yours; it fights a weak body.", {}, {}),
    (W, "fenrir", ["precision", "close", "heavy"], 0.8, 4, False, "SCAR-UH Fenrir fires slow, heavy bursts. D-pad up selects the single 10-gauge shot. Hold it for the Hati: short, suppressed, faster, and it kicks harder.", {}, {}),
    (W, "kestrel", ["precision", "heavy"], 0.8, 4, False, "AMR-50 Kestrel. A semi-auto .50 BMG with a 6× rangefinding scope. Hits hard. Aim for the HK-09 scanner.", {}, {}),
    (W, "flamethrower", ["close", "heavy"], 0.7, 5, False, "Type 1-1 flamethrower. RT pours burning fuel that sticks to men and floors. D-pad up shuts the igniter: soak them first, light it with LT.", {}, {}),
    (W, "ironstave", ["precision", "stealth", "heavy"], 0.8, 4, False, "WB-4 Ironstave warbow. Hold RT to draw. A full draw nails men to walls. X calls every arrow back through whoever's in the way; D-pad up changes the head.", {}, {}),
    # ---------------------------------------------------------- actives (mk1, mk2 overrides)
    (P, "rx9_reflex_overclock", ["precision", "mobility"], 1.0, 1, False, "",
     {"charge_max": 4.0, "world_scale": 0.4, "regen_per_s": 0.3},
     {"charge_max": 6.0, "world_scale": 0.32, "regen_per_s": 0.38}),
    (P, "sx8_urticating_setae", ["precision", "tech"], 1.0, 1, False, "LB raises the arm and slows time. Mark targets with LT, then press RT to launch the fibres. You can mark several points on the same target.",
     {"base_marks": 2, "max_marks": 2, "strength_ref": 1.5, "cavity_damage": 240.0, "regen_per_s": 0.06},
     {"base_marks": 3, "max_marks": 4, "strength_ref": 1.3, "cavity_damage": 290.0, "regen_per_s": 0.07}),
    (P, "mw7_monofilament_whip", ["close", "mobility"], 1.0, 1, False, "",
     {"length": 4.2, "damage": 70.0},
     {"length": 5.4, "damage": 85.0}),
    (P, "kr5_ram_thrusters", ["mobility", "heavy"], 1.0, 1, False, "Aim where you want to go and press LB. The shoulder jets ram you through anyone in the way.",
     {"charge_max": 1.0, "dash_speed": 21.0, "ram_multiplier": 1.3, "regen_per_s": 0.16},
     {"charge_max": 2.0, "dash_speed": 24.0, "ram_multiplier": 1.55, "regen_per_s": 0.19}),
    (P, "tc4_thermoptic_shroud", ["stealth"], 1.0, 1, False, "LB toggles the cloak. Enemies can still hear you and spot you at close range. Firing costs charge and briefly gives you away.",
     {"charge_max": 4.0, "reveal_m": 5.0, "shot_reveal_time": 1.8},
     {"charge_max": 7.0, "reveal_m": 4.0, "shot_reveal_time": 1.4}),
    (P, "bw6_fan_shield", ["heavy", "close"], 1.0, 1, False, "",
     {"charge_max": 7.0, "break_cooldown": 8.0, "bash_bonus": 1.2},
     {"charge_max": 10.5, "break_cooldown": 6.5, "bash_bonus": 1.4}),
    (P, "nt5_mesh_arm", ["close", "tech"], 1.0, 1, False, "LB unfolds the claw. Aim and press RT to pull an enemy in as a shield. Press RT again to throw him.",
     {"reach": 10.0, "charge_max": 2.0, "max_throw": 22.0},
     {"reach": 14.0, "charge_max": 3.0, "max_throw": 28.0}),
    (P, "sd3_shrike_drone", ["tech", "stealth"], 1.0, 2, False, "LB launches a drone. Fly with the left stick and look with the right stick. {jump} climbs, {slide} descends and RT detonates. LB cuts the link. Your body stays behind.",
     {"charge_max": 1.0, "battery": 12.0, "blast_radius": 4.5, "blast_damage": 220.0},
     {"charge_max": 2.0, "battery": 17.0, "blast_radius": 5.5, "blast_damage": 260.0}),
    (P, "ad2_arc_projector", ["tech", "close"], 1.0, 2, False, "Aim at an enemy and press LB to discharge the shoulder arc. It draws on your power reserve and leaves your gun free.",
     {"chains": 0, "max_chains": 2, "charge_max": 1.0, "damage": 100.0},
     {"chains": 1, "max_chains": 4, "damage": 115.0}),
    (P, "gx4_gauss_arm", ["heavy", "tech"], 1.0, 1, True, "LB raises the coilgun. Fire through enemies and thin cover with RT. Press LB again to fold the arm and let it reload.",
     {"charge_max": 4.0, "regen_per_s": 0.18},
     {"charge_max": 7.0, "regen_per_s": 0.22}),
    (P, "hv3_harvester_hive", ["close", "tech"], 1.0, 1, False, "Aim at a nearby enemy and press LB. The hive sends microdrones to strip the target and repair your body when they return.",
     {"heal_share": 0.22, "reach": 10.0, "strip_time": 1.0, "speed_out": 30.0, "regen_per_s": 0.032},
     {"heal_share": 0.3, "reach": 13.0, "strip_time": 0.85, "speed_out": 36.0, "regen_per_s": 0.038}),
    (P, "lc6_lorentz_catcher", ["heavy", "tech"], 1.0, 1, True, "Hold LB to trap incoming rounds in front of your palm. Aim and release LB to return the captured rounds in a spread.",
     {"base_capacity": 15, "min_capacity": 10, "max_capacity": 30, "charge_max": 3.0},
     {"base_capacity": 26, "min_capacity": 15, "max_capacity": 60, "charge_max": 4.5}),
    (P, "vj4_vector_thrusters", ["mobility", "close"], 1.0, 1, False, "",
     {"charge_max": 3.0, "regen_per_s": 0.85, "graze_s": 0.0},
     {"charge_max": 4.0, "regen_per_s": 1.1, "graze_s": 0.0}),
    (P, "ps2_acoustic_lure", ["stealth", "tech"], 1.0, 1, False, "",
     {"charge_max": 1.0, "duration": 6.0, "flash_radius": 0.0},
     {"charge_max": 2.0, "duration": 7.5, "flash_radius": 4.0}),
    (P, "pd6_piledriver", ["close", "heavy", "mobility"], 1.0, 1, False, "",
     {"charge_max": 8.0, "punch_damage": 72.0, "slam_radius": 4.0, "slam_damage": 165.0},
     {"charge_max": 10.0, "punch_damage": 88.0, "slam_radius": 5.0, "slam_damage": 205.0}),
    (P, "cw7_crosswire", ["precision", "tech", "stealth"], 1.0, 1, False, "",
     {"duration": 6.0, "pulse_damage": 42.0, "burst_damage": 105.0, "burst_radius": 2.8},
     {"duration": 8.0, "pulse_damage": 54.0, "burst_damage": 130.0, "burst_radius": 3.5}),
    (P, "bl8_breakwater", ["heavy", "tech"], 1.0, 1, False, "",
     {"duration": 6.0, "max_hits": 12, "drive_range": 8.0, "base_damage": 70.0},
     {"duration": 8.0, "max_hits": 18, "drive_range": 11.0, "base_damage": 85.0}),
    (P, "xs4_switchback", ["mobility", "stealth"], 1.0, 1, False, "Hold LB and look at an enemy to mark them. Let go and the two of you trade places. Nothing is spent until you swap.",
     {"reach": 18.0, "disorient_s": 0.5, "regen_per_s": 0.125},
     {"reach": 26.0, "disorient_s": 0.65, "regen_per_s": 0.18}),
    # ---------------------------------------------------------- passives
    (P, "nl3_cortical_uplink", ["tech"], 1.0, 1, False, "", {}, {}),
    (P, "tg6_threat_graph", ["precision", "tech"], 1.0, 3, False, "", {}, {}),
    (P, "ob5_ocular_ballistics", ["precision"], 1.0, 1, False, "", {}, {}),
    (P, "ir3_thermographic_retinas", ["precision", "stealth"], 1.0, 1, False, "", {}, {}),
    (P, "vs1_vestibular_stabilizer", ["mobility", "precision"], 1.0, 1, False, "", {}, {}),
    (P, "sa2_synaptic_accelerator", ["precision", "tech"], 1.0, 1, False, "", {}, {}),
    (P, "er2_reflex_bypass", ["close", "mobility"], 1.0, 1, False, "", {}, {}),
    (P, "mr1_mesh_relay", ["tech"], 1.0, 1, False, "", {}, {}),
    (P, "tl3_titanium_skeleton", ["heavy"], 1.0, 1, False, "", {}, {}),
    (P, "cb1_carbon_sheathing", ["heavy", "mobility"], 1.0, 1, False, "", {}, {}),
    (P, "tn9_tungsten_cores", ["heavy"], 0.8, 6, False, "", {}, {}),
    (P, "em2_myofibrils", ["mobility", "close"], 1.0, 1, False, "", {}, {}),
    (P, "hm5_hydraulic_myomer", ["heavy", "close"], 0.9, 4, False, "", {}, {}),
    (P, "ft1_fast_twitch", ["mobility", "close"], 1.0, 1, False, "", {}, {}),
    (P, "hp4_hyperoxic_lungs", ["mobility"], 1.0, 1, False, "", {}, {}),
    (P, "ch2_cardiac_pump", ["heavy", "close"], 1.0, 1, False, "", {}, {}),
    (P, "pc3_power_cell", ["tech"], 1.0, 1, False, "", {}, {}),
    (P, "fb1_fuel_bladder", ["tech"], 0.8, 3, False, "", {}, {}),
    (P, "nw4_nanoweave", ["stealth", "close"], 1.0, 1, False, "", {}, {}),
    (P, "ct7_trauma_plating", ["heavy"], 0.9, 3, False, "", {}, {}),
    (P, "rp2_ram_plating", ["heavy", "close"], 1.0, 2, False, "", {}, {}),
    (P, "ab1_ablative_shell", ["stealth", "heavy"], 1.0, 2, False, "", {}, {}),
    (P, "sr3_recoil_struts", ["heavy", "precision"], 1.0, 1, False, "", {}, {}),
    (P, "ks2_striker_rams", ["close"], 1.0, 1, False, "", {}, {}),
    (P, "fc1_fire_control", ["precision"], 1.0, 1, False, "", {}, {}),
    (P, "dg3_dexterity_grafts", ["precision", "close"], 1.0, 1, False, "", {}, {}),
    (P, "gp1_setal_pads", ["mobility"], 1.0, 1, False, "", {}, {}),
    (P, "kd2_kinetic_dampers", ["stealth", "mobility"], 1.0, 1, False, "", {}, {}),
    (P, "sp6_sprint_pistons", ["mobility"], 1.0, 1, False, "", {}, {}),
    (P, "lf8_leg_frame", ["heavy"], 1.0, 2, False, "", {}, {}),
    (P, "dl1_dorsal_load_frame", ["heavy"], 0.8, 4, False, "", {}, {}),
    (P, "sb2_spinal_bus", ["tech"], 0.7, 5, False, "", {}, {}),
    (P, "hs5_heat_sinks", ["tech", "heavy"], 1.0, 1, False, "", {}, {}),
    (P, "cm1_chromatophore_mesh", ["stealth"], 1.0, 1, False, "", {}, {}),
    (P, "ds2_dermal_lattice", ["heavy"], 1.0, 1, False, "", {}, {}),
    (P, "hn1_hemostatic_nanites", ["close", "heavy"], 1.0, 2, False, "", {}, {}),
    (P, "oc2_respirocytes", ["mobility", "stealth"], 1.0, 1, False, "", {}, {}),
    (P, "cb4_cryo_baffle", ["stealth", "tech"], 1.0, 1, False, "", {}, {}),
    (P, "dt2_dual_band_relay", ["tech", "stealth"], 1.0, 1, False, "", {}, {}),
    (P, "sb4_subsonic_baffle", ["stealth", "precision"], 1.0, 2, False, "", {}, {}),
    (P, "sv3_salvage_optics", ["tech", "stealth", "precision"], 1.0, 1, False, "", {}, {}),
    (P, "kd4_gyro_knees", ["mobility", "close"], 1.0, 1, False, "", {}, {}),
    (P, "km1_kinetic_dynamo", ["mobility", "tech"], 1.0, 2, False, "", {}, {}),
    (P, "ql2_mag_holsters", ["mobility", "precision"], 1.0, 2, False, "", {}, {}),
    (P, "af1_aero_shroud", ["mobility", "stealth"], 1.0, 1, False, "", {}, {}),
    (P, "sr7_stim_reservoir", ["close", "mobility"], 1.0, 2, False, "", {}, {}),
    (P, "pc5_phase_sink", ["heavy", "tech", "stealth"], 1.0, 3, False, "", {}, {}),
    (P, "fr2_modular_rails", ["heavy", "mobility", "close"], 1.0, 2, False, "", {}, {}),
    # Let a Handler requisition the key in time for the first Hunter-Killer.
    (P, "rk8_requisition_key", ["tech", "heavy"], 1.5, 4, False,
     "Aim at a Hunter-Killer and tap LB. Mk I: it's on your side for 30 seconds. Mk II: you pilot it for 45. Mk III: no time limit, until it goes down or you tap LB.",
     {"mark": 1, "duration": 30.0, "reach": 35.0, "deploy_time": 0.85, "regen_per_s": 0.04},
     {"mark": 2, "duration": 45.0, "reach": 45.0, "deploy_time": 0.60, "regen_per_s": 0.05}),
]

# (name, description, parts, starter actives, primary, secondary, core_chain, recommended_weapons, badge_color_rgba)
DOCTRINES = [
    ("Phantom", "Stealth, cloak, and drone recon: cortical uplink, respirocyte cooling, kinetic dampers. Feeds stealth and tech.",
     ["nl3_cortical_uplink", "oc2_respirocytes", "kd2_kinetic_dampers"],
     ["tc4_thermoptic_shroud", "sd3_shrike_drone", "ps2_acoustic_lure"], "stealth", "tech",
     ["tc4_thermoptic_shroud", "sd3_shrike_drone", "cb4_cryo_baffle", "sb4_subsonic_baffle",
      "cw7_crosswire", "ir3_thermographic_retinas", "cm1_chromatophore_mesh", "sv3_salvage_optics"],
     ["pistol_57", "mp5", "m14p"], (0.36, 0.86, 0.78, 1.0)),
    ("Velocity", "Run-and-gun hyper-mobility: synaptic accelerator, electroactive myofibrils, vestibular stabilizer. Feeds mobility and close range.",
     ["sa2_synaptic_accelerator", "em2_myofibrils", "vs1_vestibular_stabilizer"],
     ["vj4_vector_thrusters", "mw7_monofilament_whip", "hv3_harvester_hive", "xs4_switchback"], "mobility", "close",
     ["vj4_vector_thrusters", "kd4_gyro_knees", "fr2_modular_rails", "pd6_piledriver", "km1_kinetic_dynamo",
      "ql2_mag_holsters", "af1_aero_shroud", "sp6_sprint_pistons", "ft1_fast_twitch", "sr7_stim_reservoir"],
     ["mp5", "glock22", "mossberg500", "aug"], (0.32, 0.78, 1.0, 1.0)),
    ("Reaper", "Close work, clinch, and lifesteal: titanium skeleton, myofibrils, synaptic accelerator. Feeds close quarters and mobility.",
     ["tl3_titanium_skeleton", "em2_myofibrils", "sa2_synaptic_accelerator"],
     ["mw7_monofilament_whip", "kr5_ram_thrusters", "nt5_mesh_arm", "hv3_harvester_hive", "pd6_piledriver"], "close", "mobility",
     ["hv3_harvester_hive", "pd6_piledriver", "ks2_striker_rams", "rp2_ram_plating", "er2_reflex_bypass",
      "hm5_hydraulic_myomer", "sr7_stim_reservoir", "hn1_hemostatic_nanites", "mw7_monofilament_whip"],
     ["mossberg500", "spas12", "magnum44", "mp40"], (0.95, 0.34, 0.30, 1.0)),
    ("Siege", "Heavy armour and firepower: carbon sheathing, ceramic trauma plating, subdermal heat sinks, leg frame. Feeds heavy hardware.",
     ["cb1_carbon_sheathing", "ct7_trauma_plating", "hs5_heat_sinks", "lf8_leg_frame"],
     ["bw6_fan_shield", "kr5_ram_thrusters", "bl8_breakwater", "pd6_piledriver"], "heavy", "close",
     ["bl8_breakwater", "pd6_piledriver", "dl1_dorsal_load_frame", "tn9_tungsten_cores",
      "hm5_hydraulic_myomer", "sr3_recoil_struts", "pc5_phase_sink", "ch2_cardiac_pump"],
     ["mg42", "bolter", "spas12", "m32", "flamethrower"], (1.0, 0.66, 0.24, 1.0)),
    ("Marksman", "Every round placed: synaptic accelerator, ballistic eyes, threat graph. Feeds precision and tech.",
     ["sa2_synaptic_accelerator", "ob5_ocular_ballistics", "tg6_threat_graph"],
     ["sx8_urticating_setae", "cw7_crosswire"], "precision", "tech",
     ["sx8_urticating_setae", "cw7_crosswire", "fc1_fire_control", "dt2_dual_band_relay", "dg3_dexterity_grafts",
      "vs1_vestibular_stabilizer", "sr3_recoil_struts", "cb1_carbon_sheathing"],
     ["m14p", "governor", "aug", "rail_carbine", "ironstave"], (0.92, 0.84, 0.42, 1.0)),
    ("Handler", "Remote tech and arc chains: cortical uplink, betavoltaic power cell, mesh relay. Feeds tech and precision.",
     ["nl3_cortical_uplink", "pc3_power_cell", "mr1_mesh_relay"],
     ["sd3_shrike_drone", "ad2_arc_projector", "cw7_crosswire", "ps2_acoustic_lure"], "tech", "precision",
     ["rk8_requisition_key", "fb1_fuel_bladder", "cw7_crosswire", "ps2_acoustic_lure", "sb2_spinal_bus",
      "fc1_fire_control", "cb4_cryo_baffle", "ad2_arc_projector", "sv3_salvage_optics"],
     ["aug", "slagger", "splinter", "rail_carbine"], (0.66, 0.56, 1.0, 1.0)),
]

STARTER_WEAPONS = ["pistol_57", "mp5", "mossberg500"]

# (role, cost, first wave, weight, weight per wave, min weight, max count, max count late, late wave)
ROSTER = [
    ("blue_lantern", 1.0, 1, 3.0, -0.15, 0.4, 0, 0, 10),
    ("gunman", 2.0, 1, 2.0, 0.0, 0.05, 0, 0, 10),
    ("enforcer", 3.0, 2, 0.8, 0.06, 0.05, 0, 0, 10),
    ("hatchet_man", 2.0, 4, 1.1, 0.04, 0.05, 3, 5, 10),
    ("red_pole", 4.0, 3, 0.35, 0.02, 0.05, 1, 2, 10),
    # Attack dogs (owner, 2026-11-17; design §8.8b): cheap, fast, come in twos and threes.
    ("attack_dog", 1.5, 6, 1.0, 0.03, 0.1, 3, 5, 12),
    # Triad Flamer (owner, 2026-11-23; design §8.8c): agile aerosol-and-lighter arsonist; shoot the can.
    ("flamer", 3.0, 7, 0.8, 0.03, 0.05, 2, 3, 12),
    # Bruiser (a Saiga-12K since 2026-12-25; before that an Ithaca pump gun) and Grenadier (M32 lobs, black bandana), 2026-12-01
    # (owner; design §8.8d, §8.8e). The Enforcer is now the .44 Magnum man who rushes cover to cover.
    ("bruiser", 3.0, 2, 0.7, 0.04, 0.05, 0, 0, 10),
    ("grenadier", 3.5, 3, 0.55, 0.03, 0.05, 1, 2, 10),
    # Two-person MG42 heavy-weapons team (Gunner + Ammo Bearer; design §8.8f): carries out, sets down,
    # pins open areas with sustained 7.62x51mm fire. Cost covers both men; spawns paired mg42_loader.
    ("mg42_gunner", 4.5, 8, 0.35, 0.02, 0.05, 1, 2, 14),
    ("marksman", 4.0, 7, 0.48, 0.025, 0.05, 1, 2, 14),
    ("shield_man", 4.0, 9, 0.62, 0.025, 0.05, 1, 2, 14),
    ("emp_specialist", 5.0, 12, 0.42, 0.02, 0.05, 1, 1, 12),
    # Shared slot for the ground and turbine variants, which use the same chassis.
    ("hk09", 5.0, 6, 0.75, 0.035, 0.1, 1, 1, 10),
    # HK-12 heavy destroyer (owner, 2026-12-22; design §8.8k): rare, never beside another machine.
    ("hk12", 8.0, 13, 0.12, 0.004, 0.05, 1, 1, 13),
]

# Boss roles, in order (data/enemies/<role>.tres, each with a BossConfig).
BOSSES = ["incense_master", "straw_sandal", "white_paper_fan", "vanguard"]


def f(x):
    if isinstance(x, bool):
        return "true" if x else "false"
    if isinstance(x, int):
        return str(x)
    if isinstance(x, float):
        s = repr(x)
        return s if "." in s or "e" in s else s + ".0"
    return x


def esc(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def sn_array(items):
    return "Array[StringName]([" + ", ".join('&"%s"' % t for t in items) + "])"


def vdict(d):
    if not d:
        return "Dictionary[StringName, Variant]({})"
    body = ",\n".join('&"%s": %s' % (k, f(v)) for k, v in d.items())
    return "Dictionary[StringName, Variant]({\n" + body + "\n})"


def main():
    ext = []  # (type, path, id)
    ids = {}

    def ext_id(typ, path):
        if path not in ids:
            ids[path] = "e%d" % (len(ids) + 1)
            ext.append((typ, path, ids[path]))
        return ids[path]

    s_cfg = ext_id("Script", "res://src/run/survival_config.gd")
    s_item = ext_id("Script", "res://src/run/run_item.gd")
    s_doc = ext_id("Script", "res://src/run/doctrine.gd")
    s_enemy = ext_id("Script", "res://src/run/wave_enemy.gd")
    s_part = ext_id("Script", "res://src/body/part_data.gd")
    s_active = ext_id("Script", "res://src/augments/active_part_data.gd")
    s_weapon = ext_id("Script", "res://src/weapons/weapon_data.gd")
    frame = ext_id("Resource", "res://data/player/body_default.tres")

    def res(kind, id):
        path = "res://data/weapons/%s.tres" % id if kind == W else "res://data/body/parts/%s.tres" % id
        if not os.path.exists(os.path.join(ROOT, path[6:])):
            raise SystemExit("missing " + path)
        return ext_id("Resource", path)

    subs = []
    pool_ids = []
    for i, (kind, id, tags, weight, min_wave, boss, blurb, mk1, mk2) in enumerate(POOL):
        sid = "item_%d" % i
        lines = ['[sub_resource type="Resource" id="%s"]' % sid, 'script = ExtResource("%s")' % s_item,
                 'item = ExtResource("%s")' % res(kind, id), "tags = " + sn_array(tags), "weight = " + f(weight),
                 "min_wave = %d" % min_wave, "boss_only = " + f(boss)]
        if blurb:
            lines.append("blurb = " + esc(blurb))
        if mk1:
            lines.append("mk1 = " + vdict(mk1))
        if mk2:
            lines.append("mk2 = " + vdict(mk2))
        subs.append("\n".join(lines))
        pool_ids.append(sid)
    doc_ids = []
    for i, (name, desc, parts, starters, prim, sec, chain, rec_guns, col) in enumerate(DOCTRINES):
        sid = "doctrine_%d" % i
        lines = ['[sub_resource type="Resource" id="%s"]' % sid, 'script = ExtResource("%s")' % s_doc,
                 "display_name = " + esc(name), "description = " + esc(desc),
                 'parts = Array[ExtResource("%s")]([' % s_part + ", ".join('ExtResource("%s")' % res(P, p) for p in parts) + "])",
                 'starter_actives = Array[ExtResource("%s")]([' % s_active + ", ".join('ExtResource("%s")' % res(P, p) for p in starters) + "])",
                 'primary_tag = &"%s"' % prim, 'secondary_tag = &"%s"' % sec,
                 "core_chain = " + sn_array(chain),
                 "recommended_weapons = " + sn_array(rec_guns),
                 "badge_color = Color(%s, %s, %s, %s)" % (f(col[0]), f(col[1]), f(col[2]), f(col[3]))]
        subs.append("\n".join(lines))
        doc_ids.append(sid)
    for b in BOSSES:
        if not os.path.exists(os.path.join(ROOT, "data", "enemies", b + ".tres")):
            raise SystemExit("missing boss " + b)
    ros_ids = []
    for i, (role, cost, first, w, wpw, wmin, cap, cap_late, late) in enumerate(ROSTER):
        if not os.path.exists(os.path.join(ROOT, "data", "enemies", role + ".tres")):
            raise SystemExit("missing enemy " + role)
        sid = "enemy_%d" % i
        subs.append("\n".join(['[sub_resource type="Resource" id="%s"]' % sid, 'script = ExtResource("%s")' % s_enemy,
                               "role = " + esc(role), "cost = " + f(cost), "first_wave = %d" % first, "weight = " + f(w),
                               "weight_per_wave = " + f(wpw), "min_weight = " + f(wmin), "max_count = %d" % cap,
                               "max_count_late = %d" % cap_late, "late_wave = %d" % late]))
        ros_ids.append(sid)
    starters = [res(W, w) for w in STARTER_WEAPONS]
    main_lines = ["[resource]", 'script = ExtResource("%s")' % s_cfg, 'frame = ExtResource("%s")' % frame,
                  'doctrines = Array[ExtResource("%s")]([' % s_doc + ", ".join('SubResource("%s")' % d for d in doc_ids) + "])",
                  'starter_weapons = Array[ExtResource("%s")]([' % s_weapon + ", ".join('ExtResource("%s")' % w for w in starters) + "])",
                  'pool = Array[ExtResource("%s")]([' % s_item + ", ".join('SubResource("%s")' % p for p in pool_ids) + "])",
                  'roster = Array[ExtResource("%s")]([' % s_enemy + ", ".join('SubResource("%s")' % r for r in ros_ids) + "])",
                  "bosses = Array[String]([" + ", ".join(esc(b) for b in BOSSES) + "])"]
    out = ['[gd_resource type="Resource" script_class="SurvivalConfig" load_steps=%d format=3]' % (len(ext) + len(subs) + 1), ""]
    for typ, path, eid in ext:
        out.append('[ext_resource type="%s" path="%s" id="%s"]' % (typ, path, eid))
    out.append("")
    for sb in subs:
        out.append(sb)
        out.append("")
    out.append("\n".join(main_lines))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as fh:
        fh.write("\n".join(out) + "\n")
    # Small map overrides share the full authored pool, including resource identity.
    for name, landmark, jammer, drop, lift, weights in [
        ("hotel", "RECEPTION", (0, 0, -11), (0, 0, 0), 1.65,
         {"bruiser": 2.0, "shield_man": 2.1, "enforcer": 1.5, "marksman": 0.6}),
        ("jungle", "LONGHOUSE", (-8, 0.85, -5.4), (-6, 0, 3), 0.0,
         {"hatchet_man": 1.8, "attack_dog": 2.0, "flamer": 1.6, "marksman": 1.9}),
        ("island", "THE HOUSE", (0, 4.05, -5.0), (-3.5, 3.05, 6.9), 0.0,
         {"hatchet_man": 1.7, "enforcer": 1.7, "bruiser": 1.4, "attack_dog": 0.8, "marksman": 1.2}),
    ]:
        with open(os.path.join(os.path.dirname(OUT), "survival_" + name + ".tres"), "w") as fh:
            fh.write('[gd_resource type="Resource" script_class="SurvivalConfig" format=3]\n\n'
                     '[ext_resource type="Script" path="res://src/run/survival_config.gd" id="1"]\n'
                     '[ext_resource type="Resource" path="res://data/run/survival.tres" id="2"]\n\n'
                     '[resource]\nscript = ExtResource("1")\nbase = ExtResource("2")\n'
                     'landmark = %s\njammer_at = Vector3%s\ndrop_at = Vector3%s\nlift_bias = %s\n'
                     'weights = Dictionary[String, float]({%s})\n' % (
                         esc(landmark), jammer, drop, f(lift),
                         ", ".join(esc(role) + ": " + f(w) for role, w in weights.items())))
    print("wrote", OUT, len(POOL), "items,", len(DOCTRINES), "doctrines,", len(ROSTER), "enemy types")


if __name__ == "__main__":
    main()
