"""Everything the triads, their bosses and the Handler say (docs/design.md §8.13).

Owner, 2026-12-22: "I want a lot of Cantonese phrases for authenticity, but we
will have subtitles for when they are used."

Each line is (subtitle, spoken). The subtitle is always English; `spoken` is
what Eleven v4 is given, with [tags] that direct it and aren't read out. A
line with Chinese characters in it is Cantonese (`is_cantonese`): the HUD sets
its subtitle in italics. Written in colloquial Cantonese characters (佢 喺 唔
咗 嘅), which is also what keeps the model from reading them as Mandarin.

Men don't all know the same lines. Each voice records a few of a situation's
lines (`pick`), so two gunmen shout different things. Line numbers are file
names: add new lines at the end, never reorder.

Edit this file, then run build_elevenlabs_voices.py --stage lines (paid) and
--stage export, which also writes src/ai/voice_lines.gd.
"""
import re

HAN = re.compile(r"[\u3400-\u9fff]")

# situation: (how it's delivered, [(subtitle, spoken), ...])
LINES = {
    "contact": ("shouting, alarmed", [
        ("Augment!", "AUGMENT! 改造人呀！"),
        ("Contact!", "CONTACT!"),
        ("It's him, the augment!", "係佢呀！係嗰個改造人呀！"),
        ("There! Shoot him!", "There! SHOOT him!"),
        ("Over there!", "喺嗰邊呀！"),
        ("He's right here! Open fire!", "佢喺度呀！開槍呀！"),
        ("Kill him! Kill the augment!", "打死佢！打死個改造人！"),
        ("He's here! Brothers, he's here!", "佢嚟咗呀！兄弟，佢嚟咗呀！"),
        ("I see the bastard!", "我見到個仆街喇！"),
        ("Drop him! Now!", "打冧佢！即刻打冧佢！"),
    ]),
    "flee": ("yelling, terrified", [
        ("Run!", "RUN! 走呀！"),
        ("Pull back!", "後退呀！快啲後退！"),
        ("He's a machine!", "He's a MACHINE!"),
        ("Get out of here!", "快啲走呀！走呀！"),
        ("He's not human! Run!", "佢唔係人嚟㗎！走呀！"),
        ("Forget the money! I'm out!", "啲錢我唔要喇！我走先！"),
        ("We can't beat him! Go!", "打佢唔過㗎！走啦！"),
        ("I don't want to die here!", "我唔想死喺度呀！"),
    ]),
    "surrender": ("begging, panicked", [
        ("Don't shoot!", "Don't SHOOT! 唔好開槍呀！"),
        ("I give up!", "我投降呀！我投降喇！"),
        ("Please! Enough!", "Please! ENOUGH!"),
        ("Don't kill me! I'm begging you!", "唔好殺我呀！求下你！"),
        ("I've got a wife and kids!", "我有老婆仔女㗎！"),
        ("I put it down! Look, no gun!", "我放低咗喇！你睇，冇槍喇！"),
        ("Big brother, let me go!", "大佬，放過我啦！"),
    ]),
    "cower": ("whimpering, terrified", [
        ("No! No! No!", "唔好！唔好！唔好呀！"),
        ("Help me!", "救命呀！救我呀！"),
        ("Stay away from me!", "Stay AWAY from me!"),
        ("Don't come near me!", "唔好過嚟呀！"),
        ("Mother, save me...", "阿媽，救我呀..."),
        ("Don't look at me... don't look at me...", "唔好望過嚟... 唔好望過嚟呀..."),
    ]),
    "gut": ("crying out in pain", [
        ("I'm hit! I'm hit!", "我中槍呀！我中咗槍呀！"),
        ("Argh, my guts!", "AAARGH! My GUTS!"),
        ("I'm hit! Help me!", "I'm HIT! 救我呀！"),
        ("It hurts! It hurts!", "好痛呀！好痛呀！"),
        ("I'm bleeding! It won't stop!", "流血呀！止唔住呀！"),
        ("My stomach!", "我個肚呀！"),
    ]),
    "legs": ("screaming in pain", [
        ("My legs!", "我對腳呀！"),
        ("I can't walk!", "I can't WALK!"),
        ("My leg! I can't get up!", "我隻腳呀！我起唔到身呀！"),
        ("Somebody help me up!", "邊個嚟扶下我呀！"),
    ]),
    "reload": ("shouting over gunfire", [
        ("Reloading!", "RELOADING!"),
        ("Cover me, reloading!", "掩護我呀！換緊彈呀！"),
        ("Changing mag!", "換緊子彈呀！"),
        ("I'm out! Cover me!", "冇子彈喇！睇住我！"),
        ("Wait, wait! I'm empty!", "等陣！等陣！我冇彈呀！"),
        ("Loading! Keep shooting!", "入緊彈呀！你哋繼續開槍！"),
    ]),
    "man_down": ("shocked, angry shout", [
        ("Man down!", "Man DOWN!"),
        ("They got Ah-Keung!", "They GOT Ah-Keung!"),
        ("He's dead! He's dead!", "佢死咗喇！佢死咗喇！"),
        ("Brother's down!", "兄弟冧咗呀！"),
        ("He killed Ah-Keung!", "佢殺咗阿強呀！"),
        ("Bastard! You'll pay with your life!", "仆街！我要你填命！"),
        ("We lost another one!", "又死多個呀！"),
        ("For our brother! Get him!", "同兄弟報仇呀！"),
    ]),
    "officer_down": ("shocked, shouting", [
        ("They got the Red Pole!", "They got the RED POLE!"),
        ("The Red Pole is down!", "紅棍冧咗呀！"),
        ("The boss is dead! What do we do?", "大佬死咗呀！點算呀？"),
        ("Boss! No!", "大佬呀！唔好呀！"),
    ]),
    "pinned": ("shouting, under fire", [
        ("I'm pinned!", "I'm PINNED!"),
        ("Keep your heads down!", "趴低呀！全部趴低！"),
        ("He's got us pinned!", "我哋俾佢壓住晒呀！"),
        ("I can't move! Help!", "我郁唔到呀！幫手呀！"),
        ("Get down! He's shooting!", "踎低！佢開緊槍呀！"),
        ("Where's my backup?!", "啲人呢？啲人去咗邊呀？"),
    ]),
    "lost": ("tense, shouting", [
        ("Where'd he go?", "佢去咗邊呀？"),
        ("I lost him!", "I LOST him!"),
        ("Find him!", "搵佢出嚟！"),
        ("I can't see him!", "我睇唔到佢呀！"),
        ("He's gone! Be careful!", "佢唔見咗呀！小心啲！"),
        ("Damn, he's fast!", "頂，佢好快手呀！"),
    ]),
    "advance": ("aggressive yell", [
        ("Move up!", "上呀！上呀！"),
        ("Rush him!", "RUSH him!"),
        ("Go, go, go!", "Go, go, GO!"),
        ("Everybody, charge!", "全部人，衝呀！"),
        ("He's only one man! What are you scared of?", "佢得一個人咋！驚咩呀！"),
        ("Follow me! Go!", "跟住我！上！"),
        ("Surround him!", "圍住佢呀！"),
    ]),
    "burning": ("screaming, on fire", [
        ("I'm burning!", "着火呀！我着火呀！"),
        ("Put it out!", "Put it OUT! PUT IT OUT!"),
        ("It's hot! Water! Water!", "好熱呀！水呀！水呀！"),
        ("Help! It's burning me alive!", "救命呀！燒死我喇！"),
    ]),
    "grabbed": ("struggling, panicked, half choked", [
        ("Get off me!", "Get OFF me!"),
        ("Let me go!", "放手呀！放開我呀！"),
        ("Don't shoot! It's me!", "咪開槍呀！係我呀！"),
        ("He's too strong... help!", "佢好大力呀... 救命呀！"),
        ("Shoot him! Don't hit me!", "打佢呀！唔好打中我呀！"),
    ]),
    "limb_off": ("screaming in shock", [
        ("My arm! My arm!", "我隻手呀！我隻手呀！"),
        ("Oh god, my arm!", "Oh GOD, my ARM!"),
        ("My arm's gone!", "我隻手冇咗呀！冇咗呀！"),
        ("My arm! Where's my arm?!", "我隻手呢？我隻手去咗邊呀？"),
    ]),
    "rally": ("commanding roar", [
        ("Hold your ground!", "HOLD your ground! 企定定！"),
        ("Nobody runs!", "NOBODY runs! 邊個敢走？"),
        ("Whoever runs, I'll cut him down myself!", "邊個走，我就斬死邊個！"),
        ("Stand here and fight!", "企喺度同我打！"),
        ("You run, you answer to me!", "You run, you answer to ME!"),
        ("Remember the oath you swore!", "記住你哋發過嘅誓！"),
    ]),
    "flank": ("shouting orders", [
        ("Flank him!", "FLANK him!"),
        ("Go around!", "兜過去呀！"),
        ("Get on his side!", "去佢側邊！"),
        ("Get behind him!", "兜去佢後面呀！"),
        ("Split up! Two on each side!", "分開走！一邊兩個！"),
        ("Box him in!", "包抄佢呀！"),
    ]),
    "suppress": ("yelling over gunfire", [
        ("Covering fire!", "COVERING FIRE!"),
        ("Pin him down!", "壓住佢呀！"),
        ("Keep him down!", "唔好俾佢出頭呀！"),
        ("Keep shooting! Don't stop!", "繼續開槍！唔好停！"),
        ("Give him everything!", "射晒啲子彈埋去！"),
        ("Don't let him move!", "唔好俾佢郁呀！"),
    ]),
    "hunt": ("calling out, tense", [
        ("Spread out, find him!", "Spread OUT, find him!"),
        ("He's close, find him!", "佢喺附近咋，搵佢！"),
        ("Check every corner!", "每個角落都要睇下！"),
        ("Come out, you coward!", "出嚟呀！冇膽鬼！"),
        ("How long can you hide? Come out!", "你匿得幾耐呀？出嚟啦！"),
        ("Shh... did you hear that?", "[whispering, scared] 殊... 你聽唔聽到呀？"),
        ("Watch your back!", "小心後面呀！"),
        ("Whoever gets him, the boss pays!", "邊個搞掂佢，大佬有賞！"),
    ]),
    "cloak_vanish": ("shocked, shouting", [
        ("Where the hell—he just vanished!", "Where the HELL... he just VANISHED!"),
        ("Optical cloak! Watch your backs!", "OPTICAL CLOAK! 小心後面呀！"),
        ("He's invisible! Sweep the street!", "佢隱咗形呀！掃晒條街佢！"),
        ("He was right there! He's gone!", "頭先仲喺度㗎！唔見咗喇！"),
        ("Can't see him! Just shoot!", "睇唔到佢呀！亂咁射啦！"),
    ]),
    "drone_spotted": ("alarmed shout", [
        ("Drone! Shoot it out of the sky!", "無人機呀！射佢落嚟呀！"),
        ("Watch the air—suicide drone!", "Watch the AIR! Suicide drone!"),
        ("Eyes up! Killer drone incoming!", "睇住上面呀！無人機飛緊過嚟！"),
        ("There's something flying! Up there!", "有嘢飛緊呀！喺上面呀！"),
    ]),
    "hive_horror": ("horrified, screaming", [
        ("Oh god, it's eating him alive!", "Oh GOD, it's EATING him!"),
        ("Bugs! They're stripping his skin off!", "啲蟲呀！食緊佢塊皮呀！"),
        ("Stay back! Don't let those things touch you!", "唔好埋去！唔好俾啲嘢掂到呀！"),
        ("What are those things?!", "嗰啲係乜嘢嚟㗎？！"),
    ]),
    "gauss_terror": ("shocked, yelling", [
        ("That arm went right through the wall!", "佢隻手射穿咗幅牆呀！"),
        ("He's got a rail cannon on his arm!", "He's got a RAIL CANNON on his ARM!"),
        ("Cover won't hold—move!", "匿埋都冇用呀！走呀！"),
        ("What kind of arm is that?!", "嗰隻係咩手嚟㗎？！"),
    ]),
    "whip_terror": ("horrified shout", [
        ("Watch the wire! It cut him in half!", "Watch the WIRE! It cut him in HALF!"),
        ("Keep distance—razor whip!", "企遠啲呀！佢條鞭識切人㗎！"),
        ("He got cut in two!", "佢俾人切開兩截呀！"),
        ("There's a wire! Don't go near him!", "有條線呀！唔好埋去！"),
    ]),
    "catcher_shock": ("stunned, yelling", [
        ("He's catching our bullets!", "He's CATCHING our BULLETS!"),
        ("Stop shooting—he's throwing it back!", "咪開槍呀！佢掟返啲子彈過嚟呀！"),
        ("Hold fire! Magnetic shield!", "停火！佢有磁力盾呀！"),
    ]),
    "snatch_disarm": ("shocked, yelling", [
        ("He ripped my gun out of my hands!", "佢搶咗我支槍呀！"),
        ("Watch it, he took Ah-Fai's piece!", "小心呀！佢攞咗阿輝支槍呀！"),
        ("My weapon—he's got it!", "My WEAPON! He's GOT it!"),
    ]),
    "clinch_shield": ("urgent, yelling", [
        ("Hold fire! He's got one of ours!", "咪開槍呀！佢捉住咗自己人呀！"),
        ("Don't hit Ah-Ming—shoot around him!", "Don't hit Ah-MING! Shoot AROUND him!"),
        ("He's using him as a shield!", "佢攞佢嚟擋子彈呀！"),
        ("Let him go, you bastard!", "放開佢呀，仆街！"),
        ("Careful! That's our brother!", "小心呀！嗰個係自己兄弟呀！"),
    ]),
    "lure_confused": ("annoyed, then alarmed", [
        ("It's a decoy! Check the flanks!", "It's a DECOY! Check the FLANKS!"),
        ("Nothing here—just a speaker!", "冇人呀！得個喇叭咋！"),
        ("Trap! He's behind us!", "中計呀！佢喺後面呀！"),
        ("He tricked us!", "俾佢呃咗呀！"),
    ]),
    "hatchet_charge": ("screaming a battle cry, charging", [
        ("Chop him to pieces!", "斬碎佢！斬碎佢呀！"),
        ("Your chrome won't save you!", "Your CHROME won't SAVE you!"),
        ("Come here, tin man!", "Come HERE, tin man! 過嚟呀！"),
        ("I'll chop you dead!", "斬死你！斬死你呀！"),
        ("I'm taking your head!", "我要攞你個頭呀！"),
        ("I'll cut you into chunks!", "我斬到你一碌碌呀！"),
        ("Don't run! Don't run!", "[cackling, manic] 咪走呀！咪走呀！"),
    ]),
    "flamer_spray": ("gleeful, manic yell", [
        ("Cook the chrome off him!", "COOK the chrome off him!"),
        ("Burn, bastard, burn!", "BURN, bastard, BURN!"),
        ("Light him up!", "點着佢！點着佢呀！"),
        ("I'll burn you to death!", "燒死你！燒死你呀！"),
        ("Hot enough? Hot enough?!", "[giggling, yelling] 熱唔熱呀？熱唔熱呀？"),
        ("Roast pork!", "[laughing wildly] 燒豬呀！燒豬呀！"),
    ]),
    "flamer_can_panic": ("panicked yell", [
        ("Watch the can! He's aiming for the can!", "小心個罐呀！佢想射個罐呀！"),
        ("He blew Ah-Wai up!", "佢炸死咗阿偉呀！"),
    ]),
    "grenadier_lob": ("barked military shout", [
        ("40 mil out! Flush him!", "FORTY MIL out! FLUSH him!"),
        ("Lobbing one over—heads down!", "榴彈呀！趴低！"),
        ("Nowhere to hide!", "你冇埞走喇！"),
        ("Eat this!", "食咗佢啦！"),
        ("Catch, tin man!", "接住呀，鐵人！"),
    ]),
    "mg42_deploy": ("bellowing", [
        ("Tripod down—feed the belt!", "腳架落地！上彈帶呀！"),
        ("Gun's up! Pin this lane!", "GUN'S UP! PIN this lane!"),
        ("Clear the firing line!", "閃開呀！唔好擋住支機槍！"),
    ]),
    "mg42_reload": ("bellowing, urgent", [
        ("Belt's dry! Feed me!", "打晒喇！快啲上彈帶！"),
        ("Loader's down—I'm loading solo!", "LOADER'S down! 我自己嚟上彈！"),
        ("Gunner's hit! Taking the MG!", "機槍手中咗槍呀！等我嚟打！"),
    ]),
    "hk09_restart": ("urgent shout", [
        ("Hunter's down! Cover me!", "HUNTER'S down! COVER me!"),
        ("Keep him off me! I've got the cord!", "擋住佢呀！我拉緊條繩呀！"),
        ("Get that Hunter back up!", "快啲整返部機起身呀！"),
    ]),
    "boss_straw_sandal_intro": ("soft, amused, menacing", [
        ("Watch the rain. You might see me coming.", "Watch the rain... You might see me coming."),
        ("By the time you hear me, you're already dead.", "到你聽到我嗰陣... 你已經死咗喇。"),
    ]),
    "boss_straw_sandal_rage": ("sudden vicious shout", [
        ("Try keeping up now!", "Try keeping up NOW!"),
        ("Too slow! You can't catch me!", "太慢喇！你追唔到我㗎！"),
    ]),
    "boss_straw_sandal_kneel": ("beaten, breathless", [
        ("Should have stayed hidden.", "Should have... stayed hidden."),
        ("I never even saw you move...", "我連你點郁... 都睇唔到..."),
    ]),
    "boss_white_paper_fan_intro": ("measured, superior", [
        ("Every eye in this district works for me.", "Every eye in this district... works for ME."),
        ("I've read your file. It ends tonight.", "你份檔案我睇過喇。今晚，就到此為止。"),
    ]),
    "boss_white_paper_fan_rage": ("shrill, furious", [
        ("Nobody leaves until he drops!", "NOBODY leaves until he DROPS!"),
        ("Useless! All of you, useless!", "廢柴！你哋全部都係廢柴！"),
    ]),
    "boss_white_paper_fan_kneel": ("beaten, bargaining, out of breath", [
        ("Name your price.", "Name... your price."),
        ("How much do you want? I can pay...", "你要幾多錢呀？我俾得起㗎..."),
    ]),
    "boss_white_paper_fan_feed": ("alarmed, snapping", [
        ("Lost the feed! Cover me!", "冇晒畫面呀！掩護我！"),
    ]),
    "boss_vanguard_intro": ("grim, heavy, slow", [
        ("The others had orders to take you alive. I don't.", "The others had orders to take you alive. I DON'T."),
        ("This armour has never taken a step back.", "我呢副甲... 從來未退後過一步。"),
    ]),
    "boss_vanguard_rage": ("thunderous roar", [
        ("Feed me another belt!", "FEED me another BELT!"),
        ("Is that all you've got?!", "你得咁多咋？！"),
    ]),
    "boss_vanguard_kneel": ("beaten, breathing hard, calm", [
        ("Go on. Earn it.", "Go on... Earn it."),
        ("Well fought... finish it.", "打得好... 落手啦。"),
    ]),
    "boss_incense_intro": ("deep, contemptuous, menacing", [
        ("You bled my boys on my docks. Let's see what your chrome is worth!", "You bled my boys on MY docks. [roaring] Let's see what your chrome is WORTH!"),
        ("Step out, ghost. Time to settle the ledger!", "Step OUT, ghost. [roaring] Time to settle the LEDGER!"),
        ("Three sticks for my brothers. The last one's for you.", "三炷香，俾我班兄弟... 最後一炷，係你嘅。"),
    ]),
    "boss_incense_gauss": ("deep, taunting shout", [
        ("Stay still—let's test your plates!", "Stay STILL! Let's TEST your plates!"),
        ("Let's see your cover stop this!", "Let's see your cover stop THIS!"),
        ("Block this one, if you can!", "有本事就擋下呢炮呀！"),
    ]),
    "boss_incense_rage": ("enormous furious roar", [
        ("Enough games! I'll tear every wire out of you!", "ENOUGH games! I'll TEAR every WIRE out of you!"),
        ("You think you're the only one with black-market iron?!", "You think YOU'RE the only one with black-market IRON?!"),
        ("I'll rip you apart with my own hands!", "我親手拆散你呀！"),
    ]),
    "boss_incense_kneel": ("deep, beaten, breathing hard", [
        ("Do it then... finish it...", "Do it, then... finish it..."),
        ("Damn... machine...", "Damn... machine..."),
        ("My whole lodge... beaten by one man...", "我成個堂口... 輸俾一個人..."),
    ]),
}

# Wordless cries, and a few last words, in each man's own voice. The banks
# are named like Sfx's, which stay as the fallback. A subtitle only where
# there are words.
VOCALS = {
    "enemy_pain": [
        ("", "[sharp grunt of pain] HNGH!"),
        ("", "[short yelp of pain] AGH!"),
        ("", "[pained cry through clenched teeth] NNGH... AAGH!"),
        ("It hurts!", "[shocked cry of pain] AAH! 好痛呀！"),
        ("Bastard!", "[angry cry of pain] UGH! 仆街！"),
    ],
    "death_scream": [
        ("", "[screaming in agony] AAAAAAAAAGH!"),
        ("", "[long terrified scream] AAAAAAAAAAAAAH!"),
        ("", "[hoarse scream of pain, cut short] GRAAAAAGH!"),
        ("Mother!", "[screaming in agony] AAAAAH! 阿媽呀！"),
        ("Help!", "[shrieking in terror] AAAAAH! 救命呀！"),
    ],
    "burn_scream": [
        ("", "[screaming uncontrollably in panic and agony] AAAAAAAH! AAAAAAAAAH!"),
        ("", "[shrieking, gasping between screams] AAAAIIEEE! hhh... AAAAAAAGH!"),
    ],
    "death_choke": [
        ("", "[choking, gurgling] Ghhk... hhrk... khhh..."),
        ("", "[gagging, fighting for air] Hhk... hkk... ghhhl..."),
        ("Save... me...", "[choking, struggling to speak] Ghhk... 救... 救我..."),
    ],
    "death_groan": [
        ("", "[long dying groan, getting weaker] Uuuuuugh... uhhh..."),
        ("", "[heavy pained groan, collapsing] Ohhhhh... hhhh..."),
        ("Mother...", "[dying, very weak] hhh... 阿媽..."),
        ("I'm so cold...", "[dying, very weak, trembling] 我好凍呀... hhh..."),
        ("I don't want to die...", "[dying, sobbing quietly] 我唔想死呀..."),
        ("Brothers... avenge me...", "[dying, bitter, very weak] 兄弟... 幫我報仇..."),
    ],
    "death_breath": [
        ("", "[air punched out of him, one dying exhale] Hhhhhh..."),
        ("", "[rattling last breath] Hhhrrr... hhhhh..."),
    ],
    # Bosses: the roar on entering and at half health.
    "boss_roar": [
        ("", "[enormous roar of rage] RRRAAAAAAAAAAGH!"),
    ],
}

# How many of a situation's lines one man knows; `always`: lines the AI asks
# for by number (enemy.gd, mg_team.gd, lorentz_catcher.gd, player_snatch.gd).
COUNT = {
    "contact": 5, "flee": 3, "surrender": 3, "cower": 3, "gut": 3, "legs": 2, "reload": 3, "man_down": 4,
    "officer_down": 2, "pinned": 3, "lost": 3, "advance": 4, "burning": 3, "grabbed": 3, "limb_off": 2,
    "rally": 0, "flank": 3, "suppress": 3, "hunt": 4, "cloak_vanish": 3, "drone_spotted": 2, "hive_horror": 2,
    "gauss_terror": 2, "whip_terror": 2, "catcher_shock": 3, "snatch_disarm": 3, "clinch_shield": 3,
    "lure_confused": 2, "flamer_can_panic": 1, "hk09_restart": 2,
}
# Role voices are heard less than the pool's: a few lines fewer.
ROLE_COUNT = {"contact": 4, "man_down": 3, "advance": 3, "hunt": 3, "pinned": 2, "lost": 2, "flank": 2, "suppress": 2,
              "cloak_vanish": 2, "gut": 2, "grabbed": 2, "burning": 2, "reload": 2}
ALWAYS = {"cower": [1], "flamer_can_panic": [1]}
VOCAL_COUNT = {"enemy_pain": 4, "death_scream": 3, "burn_scream": 2, "death_choke": 2, "death_groan": 3, "death_breath": 2}
# Bosses fight alone at the front: fewer everyday lines, and they never beg.
BOSS_COUNT = {"contact": 2, "man_down": 2, "lost": 2, "advance": 2, "hunt": 3, "rally": 4, "pinned": 1, "burning": 1,
              "cloak_vanish": 2, "drone_spotted": 1, "catcher_shock": 3, "flank": 1, "suppress": 1}
BOSS_VOCALS = {"enemy_pain": 4, "death_scream": 2, "burn_scream": 1, "death_choke": 1, "death_groan": 1, "death_breath": 1, "boss_roar": 1}

# The default pool (enemies without a voice_pool) and the role voices.
POOL = ["ming", "sunny", "lucky", "veteran", "hothead", "dockhand"]
ROLES = {
    "recruit": {}, "bruiser": {}, "enforcer": {}, "marksman": {}, "pilot": {},
    "hatchet": {"hatchet_charge": 7}, "flamer": {"flamer_spray": 6, "flamer_can_panic": 2},
    "grenadier": {"grenadier_lob": 5}, "gunner": {"mg42_deploy": 3, "mg42_reload": 3}, "redpole": {"rally": 6},
}
# The MG42's loader is a dockhand: he takes over the gun (mg42_reload 2).
EXTRA = {"dockhand": {"mg42_deploy": [0, 1, 2], "mg42_reload": [0, 1, 2]}}
BOSSES = {"incense": "boss_incense", "sandal": "boss_straw_sandal", "fan": "boss_white_paper_fan", "vanguard": "boss_vanguard"}
HANDLER = "handler"

# The Handler's subtitles are in src/audio/radio_lines.gd; these are the
# deliveries, and the one line whose recording can't match its subtitle word
# for word (the wave number changes).
HANDLER_TAGS = {
    "intro": "[calm, low, focused]", "debut": "[urgent, controlled]", "boss_incense_warn": "[tense, urgent, low]",
    "boss_incense_dead": "[satisfied, dry]", "breather_clean": "[dry, approving]", "breather_rough": "[concerned, firm]",
    "breather_brutal": "[darkly amused]", "breather_ghost": "[quiet, impressed]", "breather_low_ammo": "[matter-of-fact]",
    "breather_hot": "[warning, dry]", "terminal_open": "[brisk, calm]",
}
HANDLER_SPOKEN = {"breather_rough_0": "Your vitals are redlining. Patch up at the terminal before the next wave hits."}


def is_cantonese(spoken):
    return bool(HAN.search(spoken))


def _some(lines, count, always, turn):
    """`count` line numbers for one voice: about two in three Cantonese, a
    different handful for each voice (`turn`)."""
    chosen = list(always)
    yue = [i for i, l in enumerate(lines) if is_cantonese(l[1]) and i not in chosen]
    eng = [i for i, l in enumerate(lines) if not is_cantonese(l[1]) and i not in chosen]
    for group in (yue, eng):
        if group:
            k = turn % len(group)
            group[:] = group[k:] + group[:k]
    while len(chosen) < min(count, len(lines)):
        have_eng = sum(not is_cantonese(lines[i][1]) for i in chosen)
        want_eng = eng and (have_eng + 1) * 3 <= count + turn % 2
        chosen.append((eng if want_eng or not yue else yue).pop(0))
    return sorted(chosen)


def voices():
    return POOL + list(ROLES) + list(BOSSES)


def pick():
    """voice -> [(kind, bank, line number, subtitle, spoken)]"""
    out = {}
    for turn, voice in enumerate(voices()):
        boss = BOSSES.get(voice)
        counts = dict(BOSS_COUNT if boss else COUNT)
        if voice in ROLES:
            counts.update(ROLE_COUNT)
            counts.update(ROLES[voice])
        rows = []
        for bank, (tag, lines) in LINES.items():
            if boss and bank.startswith(boss + "_"):
                numbers = range(len(lines))
            else:
                extra = EXTRA.get(voice, {}).get(bank, [])
                always = sorted(set(extra + ([] if boss else ALWAYS.get(bank, []))))
                numbers = _some(lines, max(counts.get(bank, 0), len(always)), always, turn)
            for i in numbers:
                sub, say = lines[i]
                rows.append(("line", bank, i, sub, say if say.startswith("[") else f"[{tag}] {say}"))
        for bank, n in (BOSS_VOCALS if boss else VOCAL_COUNT).items():
            cries = VOCALS[bank]
            wordless = [i for i, c in enumerate(cries) if not c[0]]
            worded = [i for i, c in enumerate(cries) if c[0]]
            # Mostly cries; one with words in each bank that has some (two when he dies slowly).
            words = 0 if boss or not worded else (2 if bank == "death_groan" else 1)
            chosen = [worded[(turn + j) % len(worded)] for j in range(min(words, n))]
            chosen += [wordless[(turn + j) % len(wordless)] for j in range(min(n - len(chosen), len(wordless)))]
            for i in sorted(chosen):
                rows.append(("vocal", bank, i, *cries[i]))
        out[voice] = rows
    return out


if __name__ == "__main__":
    total = chars = 0
    for voice, rows in pick().items():
        lines = [r for r in rows if r[0] == "line"]
        yue = sum(is_cantonese(r[4]) for r in lines)
        total += len(rows)
        chars += sum(len(r[4]) for r in rows)
        print(f"{voice:10} {len(lines):3} lines ({100 * yue // len(lines)}% Cantonese), {len(rows) - len(lines)} cries")
    print(total, "takes,", chars, "characters")
    used = {(r[1], r[2]) for rows in pick().values() for r in rows}
    for bank, lines in {**{k: v[1] for k, v in LINES.items()}, **VOCALS}.items():
        for i in range(len(lines)):
            if (bank, i) not in used:
                print("nobody says", bank, i, lines[i])
