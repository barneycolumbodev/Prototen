extends Node3D

# Movie Maker loads a fresh scene for each take. The name "breach-8"
# selects shot "breach" and variant 8. Frame n is local to the take.
# See timeline.py for the mapping from these frames to the final cut.

var scene
var p:Player
var wm:RollingSpawner
var cam:Camera3D
var n:=0
var shot:String
var end:int=90
var a
var b
var c
var origin:Vector3
var fw:Vector3
var rt:Vector3
var sky:=Vector3.UP
var key:OmniLight3D
var edge:OmniLight3D
var opts:PackedStringArray
var cue:float=0.0
var game:=false

func _ready():
	opts=OS.get_cmdline_user_args()
	shot=opts[-1].get_slice("-",0)
	seed(4501)
	process_physics_priority=-80
	process_priority=200
	Settings.adaptive.held=true
	var place="chinatown"
	if shot in ["shield","clinch","arc","hall","hounds"]: place="hotel"
	if shot in ["dog","jungle","hunt"]: place="jungle"
	scene=load("res://src/levels/%s/%s.tscn"%[place,place]).instantiate()
	scene.autostart_spawns=false
	add_child(scene)
	p=scene.player
	wm=scene.wave_mode
	wm._rng.seed=7206
	wm.cover_regions=[]
	wm._build_squad()
	wm.squad.new_pack()
	cam=Camera3D.new()
	add_child(cam)
	cam.near=0.025
	key=lamp(Color(0.52,0.82,1),2.0)
	edge=lamp(Color(1,0.19,0.04),4.0)
	DebugOverlay.hide()
	MusicDirector.disarm()
	for k in find_children("*","CanvasLayer",true,false): k.hide()
	p.invulnerable=true
	stage()
	paint_suit()
	end=mini(end,{"skyline":69,"rush":87,"dog":56,"hounds":73,"shield":93,"clinch":95,"jungle":89,"flame":49,"gauss":84,"air":25,"mg":53,"rail":42,"arc":34,"speed":51,"red":66,"wire":65,"kick":90,"sweep":87,"punch":106}.get(shot,end))

func paint_suit():
	var finish=BodyColors.Finish
	var paint=BodyColors.new()
	var swatches={
		"helmet":["17191f",finish.GLOSS], "visor":["f31521",finish.GLOSS],
		"undersuit":["141318",finish.MATTE], "torso":["202128",finish.SATIN],
		"arms":["a50913",finish.SATIN], "hands":["19191e",finish.SATIN],
		"legs":["222127",finish.SATIN], "boots":["141519",finish.MATTE],
		"trim":["d91623",finish.SATIN], "lights":["ff1522",finish.GLOSS]}
	for ch in swatches:
		paint.set_color(ch,Color(swatches[ch][0]))
		paint.set_finish(ch,swatches[ch][1])
	for part in p.loadout.parts:
		paint.set_color(BodyColors.part_key(part.id),Color("24232a"))
		paint.set_finish(BodyColors.part_key(part.id),finish.SATIN)
		paint.set_color(BodyColors.glow_key(part.id),Color("ff1b24"))
	p.set_colors(paint)

func lamp(tint,energy):
	var l=OmniLight3D.new()
	l.light_color=tint
	l.light_energy=energy
	l.light_cull_mask=1
	l.omni_range=6
	l.omni_attenuation=1.2
	add_child(l)
	return l

func line(pt,forward):
	origin=pt
	fw=forward.normalized()
	rt=fw.cross(sky)
	p.global_position=pt
	p.reset_camera_smoothing()
	p.set_view(atan2(-fw.x,-fw.z),0.)
	key.position=pt+sky*2.4+fw*3-rt*1.8
	edge.position=pt+sky*2+fw*8+rt*2.3

func mark(z,x=0.,y=0.):
	return origin+fw*z+rt*x+sky*y

func film():
	cam.current=true
	p.camera().hide()
	scene.atmos.follow(cam)

func frame(eye,focus,lens,tilt=0.0):
	cam.position=eye
	cam.look_at(focus)
	cam.rotate_object_local(Vector3.BACK,deg_to_rad(tilt))
	cam.fov=lens

func man(role,z,x=0.,y=0.):
	var e=wm._spawn(role,mark(z,x,y))
	e.awareness=1.
	e.last_known=p.global_position
	if e.jet:
		e.jet._rng.seed=3661
		e.jet._orbit_dir=1
		e.jet._bob_phase=0.
	return e

# Set up external camera shots here. The rest start in setup_game().
func stage():
	alt=opts[-1].get_slice("-",1).to_int()
	match shot:
		"landing":
			line(Vector3(-26,-0.1,-7.7),Vector3.RIGHT)
			film()
			a=man("hornet",10)
			if alt==2:
				w=p.weapon()
				gun("mg42")
				w._rng.seed=12
				EventBus.shot_fired.connect(func(o,pos,dir): if o==p:print("SHOT ",n," ",pos))
				EventBus.damage_applied.connect(func(d,e): if e!=p:print("HIT ",n," ",d.zone))
			end=76
		"spin":
			line(Vector3(-6,.05,22),Vector3.RIGHT)
			film()
			a=man("kite",12,0,8)
			a.jet._arrived=true
			a.jet.phase=JetBrain.Phase.HOVER
			a.jet.hover_height=8.0
			a.jet._orbit_dir=-1
			end=82
		"boss":
			line(Vector3(21,-.10,-7),Vector3.LEFT)
			a=man("incense_master",10)
			var intro=BossIntro.new()
			intro.player=p
			intro.boss=a
			intro.landing=mark(10)
			add_child(intro)
			intro._ui.hide()
			key.position=mark(8,1.3,2.9)
			edge.position=mark(11,-1,2.4)
			end=105
		"hk":
			line(Vector3(-30,-.11,-7.6),Vector3.RIGHT)
			film()
			a=HunterKiller.spawn(scene,wm.squad,mark(14))
			b=HunterKiller.spawn(scene,wm.squad,mark(16,-2.14))
			c=HunterKiller.spawn(scene,wm.squad,mark(17,2.1))
			end=51
		_:
			game=true
			setup_game()

func _physics_process(_delta):
	if game: play()
	if shot=="landing" and alt==2:
		if n>33:
			move(.42,.14)
			track(a,false,.02,0.,.33)
			burst(n>=52 and n<67)
	if shot=="spin" and n==25 and not a.jet.pack_dead:
		a.jet.fail(&"tank")
	if shot=="hk":
		if n==49 and a.state!=HunterKiller.State.STAGGER:
			a.dropkick(fw,160,1.8,23)
		if n==88 and a.state!=HunterKiller.State.PURSUIT: a._enter(HunterKiller.State.PURSUIT)
		if n<88: a._cooldown=0.8
		for h in [b,c]: h._cooldown=0.65

func _process(_delta):
	var t=n/30.
	match shot:
		"landing":
			var v=a.global_position
			var u=smoothstep(30.,67.,n)
			var down=smoothstep(27.,36.,n)
			var r=exp(-abs(n-29.)*.19)
			frame(v-fw*(4.35+u*1.26)+rt*(-2.44+t*1.33)+sky*(.44+.39*u+.07*r*sin(t*74.)),v+sky*(1.04-.36*down+.39*u)+rt*.06,30+u*2.,-6.+t*3.4)
			key.position=v-fw*2-rt*1.8+sky*2.3
			edge.position=v+fw*1.5+rt*1.8+sky*1.8
			if alt==2 and n>=40:
				var progress=smoothstep(39.,72.,n)
				var near_player=p.global_position
				var eye=near_player-fw*(1.22-progress*.55)+rt*(.75-.32*progress)+sky*(1.58+.22*progress)
				frame(eye,v+sky*.93-rt*(1.3-.46*progress),28.-progress*3.,4.-progress*5.)
				key.position=near_player-rt*.13+sky*2.5-fw*.23
				key.light_cull_mask=1|(1<<19)
				key.light_energy=3.5
				edge.position=v-fw*1.88-rt*1.12+sky*2.35
				edge.light_color=Color(.94,.76,.525)
				edge.light_energy=4.3
		"spin":
			var v=a.global_position
			var u=smoothstep(8.,53.,n)
			var arc=t*1.03
			frame(v+(fw*cos(arc)+rt*sin(arc))*(2.55+1.21*u)+sky*(1.95-u*1.6),v+sky*1.18,27+13*u,-11+u*17)
			key.position=v+rt*1.8+sky*2.5
			edge.position=v-fw*2+sky*.75
		"hk":
			var v=a.global_position
			var low=smoothstep(45.,64.,n)*(1.-smoothstep(76.,99.,n))
			a.rig.position.y=-.69*low
			a.rig.rotation.x+=.41*low
			var rise=smoothstep(71.,112.,n)
			var head=a.head_position()
			if n<50:
				frame(v-fw*(6.9-t*1.9)+rt*(2.1-t*1.75)+sky*(.15+.36*t),v+sky*(1.13+.29*t),30.,-4+t*2)
			elif n<118:
				var d=smoothstep(48.,116.,n)
				frame(v-fw*(3.0-1.65*d)+rt*(-2.3+2.99*d)+sky*(.32+.95*d),v.lerp(head,.66+.26*d)+sky*.17,31.-d*5.,-7.+d*12)
			else:
				var sprint=smoothstep(117.,165.,n)
				frame(v-fw*(6.7-4.9*sprint)+rt*(1.4-sprint*1.9)+sky*.56,v+sky*1.29,27+sprint*23,4.-sprint*8.)
			key.position=v-fw*2.15-rt*1.7+sky*2.4
			edge.position=v+fw*.9+rt*1.64+sky*2.55
			edge.light_energy=4.+6.*rise+sin(t*44.)*1.4
		_:
			if game: post()
	if n%10==0 and a is Enemy and a.jet: print("JET ",n," ",a.global_position," ",a.jet.phase)
	if n%10==0 and shot=="hk": print("HK ",n," ",a.global_position," ",a.rig.mode)
	n+=1
	if n>=end: get_tree().quit()

var w:PlayerWeapon
var aug
var once:=-1
var scored:=false
var contact:=-1
var alt:=0
var side:=0.
var walk:=0.
var lenses:=1.0
var aimspot:=Vector3.INF

func gun(id):
	var g=load("res://data/weapons/"+id+".tres")
	w.select_now(w.index_of(g.display_name))
	print("GUN ",w.data.display_name)

func fit(id):
	var lo=p.loadout.copy()
	lo.remove(&"gx4_gauss_arm")
	lo.remove(&"rx9_reflex_overclock")
	if id=="ad2_arc_projector": lo.install(LoadoutStore.LIBRARY.find(&"pc3_power_cell"))
	lo.install(LoadoutStore.LIBRARY.find(id))
	p.apply_loadout(lo)
	aug=p.augments.find(id)
	p.augments.select(aug.slot)
	print("SLOT ",aug, " ",aug.offline_reason())

var blade
var slow
func pilottrack(point:Vector3,k:float):
	var look=(point-p.camera().global_position).normalized()
	a.pilot._yaw=lerp_angle(a.pilot._yaw,atan2(-look.x,-look.z),k)
	a.pilot._pitch=lerp(a.pilot._pitch,asin(look.y),k)

func setup_game():
	alt=opts[-1].get_slice("-",1).to_int()
	w=p.weapon()
	w._rng.seed=56665
	wm.squad._rng.seed=81
	p.aim_assist=null
	EventBus.damage_applied.connect(func(d,e): if e!=p: print("HIT ",n," ",e.name," ",d.zone," ",d.amount," ",d.point))
	EventBus.killed.connect(func(e,d): print("KILL ",n," ",e.name," ",d.zone if d else ""))
	EventBus.dropkick_impact.connect(func(e,push): contact=n;print("KICK ",n," ",e.name," ",push))
	EventBus.clinch_move.connect(func(e,m): print("MOVE ",n," ",m))
	EventBus.shot_fired.connect(func(o,pos,dir): if o==p or o==a: print("SHOT ",n," ",pos," ",dir))
	match shot:
		"combo":
			line(Vector3(-20,.08,22.4 if alt==25 else 16.2),Vector3.RIGHT)
			gun("magnum44")
			var lo=p.loadout.copy()
			lo.remove(&"gx4_gauss_arm")
			lo.install(LoadoutStore.LIBRARY.find(&"nt5_mesh_arm"))
			lo.install(LoadoutStore.LIBRARY.find(&"mw7_monofilament_whip"))
			p.apply_loadout(lo)
			aug=p.augments.find(&"nt5_mesh_arm")
			blade=p.augments.find(&"mw7_monofilament_whip")
			slow=p.augments.find(&"rx9_reflex_overclock")
			p.augments.select(aug.slot)
			print("GEAR ",aug.offline_reason(),"/",blade.offline_reason(),"/",slow.offline_reason())
			a=man("gunman",10,1.5)
			b=man("enforcer",16,-2)
			c=man("gunman",16,-1.14)
			blade.contacted.connect(func(t,at,manual,prec): print("CUT ",n," ",t," ",at," ",a.body.severed," ",a.global_position))
			end=114
		"takeover":
			line(Vector3(-25,-.10,-7.5),Vector3.RIGHT)
			gun("magnum44")
			fit(&"rk8_requisition_key")
			a=HunterKiller.spawn(scene,wm.squad,mark(1.38))
			p.set_view(atan2(-fw.x,-fw.z),.34)
			key.position=mark(.21,-1.18,2.45)
			edge.position=mark(1.84,1.24,2.76)
			end=141 if alt==3 else 155
		"breach","plunge","salvo":
			if alt in [3,4]:line(Vector3(-26,-.1,-7.17),Vector3.RIGHT)
			elif alt in [2,6,8]:line(Vector3(13,.05,5.45),Vector3.LEFT)
			elif shot=="breach":line(Vector3(-23,-.115,-7.53),Vector3.RIGHT)
			else:line(Vector3(-22,.06,16.),Vector3.RIGHT)
			gun("magnum44")
			fit(&"rk8_requisition_key")
			a=HunterKiller.spawn(scene,wm.squad,mark(3),HunterKiller.ROLE if shot=="breach" else HunterKiller.AIR_ROLE)
			a.rotation.y=atan2(fw.x,fw.z)
			a.hack(3,45.)
			if shot=="breach":
				b=man("gunman",17,-1.1)
				c=man("enforcer",16,1.38)
				man("gunman",19,1.28)
				man("gunman",22,-.97)
				man("hatchet_man",16,-2.2)
				if alt>=5:
					EventBus.shot_fired.connect(func(shooter,pos,dir):
						if shooter==a:TimeControl.set_window(.265 if alt==7 else .40))
				end=90 if alt>=5 else 76
			else:
				b=man("gunman",17,-1.18)
				c=man("enforcer",17,1.41)
				man("gunman",18,-.38)
				man("gunman",25,1.)
				man("hatchet_man",22,3.)
				end=88
		"scar":
			line(Vector3(-26.,-.1,-7.64),Vector3.RIGHT)
			gun("fenrir")
			a=man("gunman",12,-1.3)
			b=man("enforcer",18.,1.86)
			c=man("gunman",20.,.67)
			end=123
		"spray","wall","reflex":
			line(Vector3(-18. if alt==2 else -14.,-.11,-7.63),Vector3.FORWARD)
			gun("fenrir" if shot=="wall" else ("aug" if shot=="reflex" else "mossberg500"))
			fit(&"rx9_reflex_overclock")
			a=man("gunman",3.67 if alt==2 else 3.4,.35)
			b=man("enforcer",3.65,3.21)
			c=man("gunman",3.3,-2.83)
			end=88
		"wire":
			line(Vector3(19,-.1,-6.2),Vector3.LEFT)
			gun("magnum44")
			fit(&"mw7_monofilament_whip")
			a=man("gunman",7.1)
			aug.contacted.connect(func(t,at,manual,prec): print("CUT ",n," ",at," ",a.body.severed))
			end=76
		"kick":
			line(Vector3(-25,-.10,-7.85),Vector3.RIGHT)
			gun("spas12")
			a=man("gunman",8.9+alt*.45)
			b=man("hatchet_man",19,-1.95)
			end=92
		"clinch":
			line(Vector3(-11,.06,5.5),Vector3.RIGHT)
			gun("mp5")
			a=man("gunman",7.4)
			b=man("gunman",14.,.25)
			c=man("enforcer",16,-.62)
			b._shot_timer=2.18
			c._shot_timer=2.19
			end=103
		"shield":
			line(Vector3(-36.2,.05,1.08),Vector3.RIGHT)
			gun("pistol_57")
			fit(&"bw6_fan_shield")
			a=man("gunman",10.6,.19)
			b=man("gunman",13.45,-.18)
			b._shot_timer=2.0
			end=94
		"hounds":
			line(Vector3(13,.05,5.45),Vector3.LEFT)
			gun("mossberg500")
			a=wm._spawn_dog(mark(11,.23))
			b=wm._spawn_dog(mark(15,-.82))
			c=wm._spawn_dog(mark(18,.64))
			end=82
		"arc":
			line(Vector3(-6,.05,12),Vector3.FORWARD)
			gun("aug")
			fit(&"ad2_arc_projector")
			a=man("gunman",10.,.1)
			b=man("hatchet_man",13,1.9)
			c=man("gunman",16.,-1.45)
			end=65
		"rush":
			line(Vector3(-36,-.12,-7.52),Vector3.RIGHT)
			gun("mp5")
			a=man("gunman",16,-1.36)
			b=man("gunman",28,1.27)
			c=man("gunman",39,-.4)
			end=94
		"air":
			line(Vector3(-8,.05,22),Vector3.RIGHT)
			gun("m14p")
			a=man("kite",14,0,6)
			a.jet._arrived=true
			a.jet.phase=JetBrain.Phase.HOVER
			a.jet.hover_height=6.
			a.jet._orbit_dir=-1
			end=34
		"blast":
			line(Vector3(21,-.1,-7.2),Vector3.LEFT)
			gun("m32")
			a=man("gunman",16.,.5)
			b=man("bruiser",15,-1.3)
			c=man("hatchet_man",19,.23)
			end=78
		"rail":
			line(Vector3(-25,-.10,-7.5),Vector3.RIGHT)
			gun("rail_carbine")
			a=HunterKiller.spawn(scene,wm.squad,mark(9.8))
			b=HunterKiller.spawn(scene,wm.squad,mark(14.,-1.7))
			end=61
		"mg":
			line(Vector3(-24,.08,15.7),Vector3.RIGHT)
			gun("mg42")
			a=man("gunman",12,1.15)
			b=man("flamer",15,-1.)
			c=man("gunman",16,1.45)
			end=76
		"gauss":
			line(Vector3(21,-.11,-7),Vector3.LEFT)
			gun("glock22")
			fit(&"gx4_gauss_arm")
			a=man("enforcer",14,.45)
			b=man("gunman",18,-.64)
			c=man("gunman",20,1.12)
			end=87
		"dog":
			line(Vector3(17,.94,7),Vector3.LEFT)
			a=wm._spawn_dog(mark(15,-.2))
			b=wm._spawn_dog(mark(18,1.2))
			c=wm._spawn_dog(mark(17,-1.77))
			film()
			end=58
		"jungle":
			line(Vector3(21,.52,6),Vector3.LEFT)
			gun("aug")
			a=man("gunman",12,.7,.5)
			b=man("hatchet_man",20.,-1.,.86)
			c=man("flamer",18.,1.32,.9)
			end=96
		"punch":
			line(Vector3(21,-.11,-7),Vector3.LEFT)
			gun("fenrir")
			a=man("incense_master",5.3)
			a.boss.go_down()
			end=113
		"optic":
			line(Vector3(-24,-.11,-7.75),Vector3.RIGHT)
			a=HunterKiller.spawn(scene,wm.squad,mark(8))
			film()
			end=74
		"flame":
			line(Vector3(-27,-.1,-7.9),Vector3.RIGHT)
			film()
			a=man("flamer",5.)
			end=68
		"claw":
			line(Vector3(-20,.08,16.2),Vector3.RIGHT)
			gun("magnum44")
			fit(&"nt5_mesh_arm")
			a=man("gunman",10,1.5)
			b=man("enforcer",15,-1.8)
			c=man("gunman",16,-1.14)
			end=97
		"skyline":
			line(Vector3(-35.,-.11,-7.),Vector3.RIGHT)
			film()
			end=72
		"sweep":
			line(Vector3(-28.,.06,20.3),Vector3.RIGHT)
			gun("pistol_57")
			fit(&"bw6_fan_shield")
			a=man("kite",14.,2.5,4.)
			b=man("kite",18.,5.7,4.8)
			for e in [a,b]:
				e.jet._arrived=true
				e.jet.phase=JetBrain.Phase.HOVER
				e.jet.hover_height=4.5 if e==a else 5.4
				e.jet._orbit_dir=1.
				e.jet._orbit_flip=5.
				e.jet._dive_wait=9.
			end=102
		"ambush":
			line(Vector3(-25,-.10,-7.5),Vector3.RIGHT)
			Engine.max_physics_steps_per_frame=10
			Engine.physics_ticks_per_second=180
			film()
			a=HunterKiller.spawn(scene,wm.squad,mark(14.,-1.35))
			key.light_color=Color(0.54,0.78,1.)
			edge.light_color=Color(1.,0.19,.045)
			end=201
		"bind":
			line(Vector3(-25,-.10,-7.5),Vector3.RIGHT)
			gun("magnum44")
			a=HunterKiller.spawn(scene,wm.squad,mark(1.38))
			p.set_view(atan2(-fw.x,-fw.z),.34)
			key.position=mark(.21,-1.18,2.45)
			key.light_energy=5.2
			edge.position=mark(1.84,1.24,2.76)
			edge.light_energy=7.7
			end=88
		"motor":
			line(Vector3(-24,-.11,-7.65),Vector3.RIGHT)
			a=HunterKiller.spawn(scene,wm.squad,mark(9.5))
			film()
			end=94
		"saw":
			line(Vector3(-23,-.11,-7.65),Vector3.RIGHT)
			a=HunterKiller.spawn(scene,wm.squad,mark(4.5))
			gun("magnum44")
			end=83
		"speed":
			line(Vector3(22,-.1,-7.8),Vector3.LEFT)
			gun("fenrir")
			a=man("gunman",14.5,.6)
			b=man("hatchet_man",23.,-1.1)
			c=man("bruiser",25.,1.1)
			end=84
		"red":
			line(Vector3(-35,-.12,-7.65),Vector3.RIGHT)
			gun("magnum44")
			a=man("hatchet_man",12,.55)
			b=man("hatchet_man",15,-1.09)
			end=72
	for e in wm.enemies:
		e._rng.seed=951+wm.enemies.find(e)*100
	if a is Enemy: print("A ",a.name)
	w.script_input(false,false)

func btn(k,down):
	if down and not Input.is_action_pressed(k): Input.action_press(k)
	if not down and Input.is_action_pressed(k): Input.action_release(k)

func stick(k,strength):
	if strength>.05: Input.action_press(k,min(1.,strength))
	else: Input.action_release(k)

func move(f,s=0.,sprint=false,jump=false,slide=false):
	stick("move_forward",f)
	stick("move_back",-f)
	stick("move_right",s)
	stick("move_left",-s)
	btn("sprint",sprint)
	btn("jump",jump)
	btn("slide",slide)

func follow(pt:Vector3,alpha=.16):
	var to=(pt-p.camera().global_position).normalized()
	var yaw=atan2(-to.x,-to.z)
	var pitch=asin(to.y)
	p.set_view(lerp_angle(p.yaw,yaw,alpha),lerpf(p.pitch,pitch,alpha))

func track(e,head=false,v=0.,h=0.,rate=.22):
	if not is_instance_valid(e) or not e.alive: return
	var body=e.body if e is Enemy else e
	var at=body.head_position() if head else body.chest_position()
	if n>1: follow(at+sky*v+rt*h,rate)

func burst(on,ads=false):
	w.script_input(on,ads)
	w.script_hold(on)

# A frame can span several physics ticks. Gate one-shot inputs with first.
func play():
	var first=once!=n
	once=n
	if shot in ["wall","spray","reflex"] and first and n==1:
		for i in range(-31,18,2):
			var pt=Vector3(i,1.38,-8.)
			var space=scene.get_world_3d().direct_space_state
			var q=space.intersect_ray(PhysicsRayQueryParameters3D.create(pt,pt+fw*18.,1))
			if q:print("PROBE ",i," ",q.position.z," ",q.collider.name)
	if shot in ["wall","spray","reflex"] and first and n%4==0:
		print("STAINS ",n," ",Gore.splat_count()," ",Gore.stain_transform(0).origin," ",Gore.stain_transform(0).basis.z)
	if first and n==3 and aug and not shot in ["arc","takeover","breach","plunge","salvo"]: p.augments.use_selected()
	match shot:
		"combo":
			move(.88 if n<19 else -.21,-.33 if n<33 else 0.)
			if n<39:track(a,false)
			elif n<59:follow(p.camera().global_position+fw*4+sky*1.7,.12)
			elif n>=61:track(a,alt<10 or alt==25,.04-.04*(alt%6),0.,.65)
			if first:
				if n==27 or n==59:aug.script_fire()
				if n==31:
					p.augments.select(blade.slot)
					p.augments.use_selected()
				if n==49:
					p.augments.select(slow.slot)
					p.augments.use_selected()
				if n==55:p.augments.select(aug.slot)
				if n==61:p.augments.select(blade.slot)
				if n==62+alt%4:blade.script_directional_lash(Vector2.RIGHT)
				if n==99:
					p.augments.select(slow.slot)
					p.augments.use_selected()
				if n%3==0:print("DUAL ",n," ",aug.grabs," ",aug.throws," ",blade.state," ",slow.state," ",blade.lash_ready()," ",blade.lash_progress()," ",a.body.head_position())
		"takeover":
			if n<83:
				btn("fire",n in [17,26,36,46,54,60,65,69,73,77])
				if first and n==5: p.clinch._start_struggle(a)
			else:
				if not a.pilot:
					move(-.56,.13)
					track(a,false,.2,0.,.3)
				if n==101 and first:p.augments.use_selected()
				if a.piloted:move(.8,-.15)
			if first and n%5==0:print("LINK ",n," ",p.clinch.struggle_taps," ",a.state," ",aug.state," ",a.link_mark," ",a.piloted)
		"breach","plunge","salvo":
			if not a.piloted:return
			if shot=="breach":
				move(.71,-.34 if n<30 else .43)
				btn("fire",n>=6 and n<=55)
				pilottrack(b.body.chest_position() if b.alive else c.body.chest_position(),.22)
			else:
				move(.38 if n<28 else 0.,-.24 if n<44 else .16,false,n<38)
				pilottrack(b.body.chest_position() if b.alive else mark(18,.44,.15),.17)
				btn("sprint",shot=="plunge" and n in [52,53])
				btn("aim",shot=="salvo" and n in [38,39])
			if first and n%5==0:print("CONSOLE ",n," ",a.state," ",a.global_position," ",a._charge," ",a.flight.diving if a.flight else false," ",a.pilot.aim)
		"scar":
			move(.62 if n<33 else .15,-.5 if n<33 else .22)
			if n<29:track(a,false,.08,0.,.28)
			elif b.alive:track(b,false,.06,0.,.137)
			else:track(c,false,.05,0.,.08)
			burst(n>=11 and n<29 or n>=39)
			if n==43 and first:TimeControl.set_window(.25)
		"wall","spray","reflex":
			move(.13 if n<24 else -.23,-.57 if n<46 else .42)
			if n<49:track(a,shot=="spray",.04,0.,.28)
			elif n<71:track(c,false,.03,0.,.16)
			else:track(b,true,.03,0.,.13)
			burst(n>=20 and n<46 or n>=56)
		"wire":
			move(.54 if n<32 else .24,-.19 if n<30 else .19)
			track(a,true,.05+alt*.035,0.,.32)
			if first and n==36:
				print("WHIP ",aug.state," ",aug.lash_ready()," ",a.body.head_position()," ",p.camera().global_position)
				aug.script_directional_lash(Vector2.RIGHT)
			if n>43 and not a.alive:
				follow(mark(7.,-.62,1.15),.023)
		"kick":
			move(1. if contact<0 else -.33,.0,true,n in [8,9,14,15,16])
			if contact<0:
				track(a,false,.04,0.,.11)
			elif n<67:
				track(a,false,.08,0.,.28)
			else: track(b,true,.0,.0,.16)
			burst((contact>=0 and n==contact+17) or n==78)
		"clinch":
			move(1. if n<21 else (.4 if n<59 else -.57),.0,n<19)
			if n<21 and p.clinch.grabs==0: track(a)
			else: follow(mark(14.,.3,1.45),.11)
			if first and n in [17,19,21,23,25] and p.clinch.grabs==0 and p.clinch.target()==a: p.clinch._press()
			if first and n==40 and p.clinch.grenade_ready(): p.clinch._start_grenade(w.grenade_slot())
		"shield":
			if first and n==41: TimeControl.set_window(.244)
			if first and n==84: TimeControl.set_window(1.0)
			move(.69 if n<46 else .91,.0)
			btn("fire",n>=17 and n<40)
			if n<41: follow(p.camera().global_position+fw*5+rt*(2.87+alt*.06)-sky*.24,.19)
			elif n<85: follow(mark(13.,.0,1.27),.19)
			else: track(b)
			if first and n>=39 and n<91: print("PATH ",n," ",aug.mode," ",aug.wind," ",aug._at," ",aug.banks," ",aug.path.struck.size())
		"hounds":
			move(.8 if n<10 else -.4,.14 if n<42 else -.22)
			var target=a if n<31 else (b if n<48 else c)
			track(target,false,.09,0,.21)
			burst(n in [25,37,50,62,74])
		"arc":
			move(1. if n<23 else .37,.11 if n<25 else -.43,true,n>=6 and n<11,n>=25 and n<33)
			if first and n in [5,33]: p.augments.use_selected()
			track(a if n<30 else (b if n<46 else c),true)
			burst(n>=44 and n<66)
		"rush":
			move(1. if n<92 else .55,.14*sin(n*.12),n<18 or n in [39,79],n>=9 and n<18 or n>=44 and n<51,n>=32 and n<40 or n>=65 and n<75)
			track(a if n<38 else (b if n<74 else c),true,.0,.0,.16)
			burst(n>=20 and n<33 or n>=50 and n<67 or n>=81 and n<102)
		"air":
			move(.68,-.22,n<10,n>=9 and n<18,n>=26 and n<33)
			track(a,false,.04,0.,.39)
			burst(n in [19],n>12)
		"blast":
			move(1.,.17,true,n>=8 and n<15,n>=25 and n<31)
			track(a,false,-.28)
			burst(n==22)
		"rail":
			move(.98 if n<20 else -.33,.14 if n<19 else -.47,n<17,n>=6 and n<10,n>=22 and n<30)
			track(a if n<38 else b,true,.0,0.,.72)
			burst(n in [16],n>=7 and n<25)
		"mg":
			move(.55,.57 if n<29 else -.42)
			track(a if n<28 else (b if n<49 else c),true)
			burst(n>=11 and n<68)

		"dog":
			pass
		"jungle":
			move(1. if n<55 else .43,.17 if n<36 else -.48,n<16,n>=10 and n<17 or n>=41 and n<46,n>=29 and n<39 or n>=62 and n<72)
			track(a if n<31 else (b if n<52 else c),true,.015,0.,.23)
			burst(n>=16 and n<=29 or n>=35 and n<49 or n>=55 and n<75)
		"gauss":
			move(.61 if n<27 else .25,.22 if n<24 else -.35)
			track(a if n<60 else b,false,.07,0.,.39)
			if first and n in [51,72]: aug.script_fire()
		"punch":
			if n<17:
				move(.93,.08)
				track(a,true)
			else:
				move(0.)
				if first and n==17: a.boss.execution.script_start()
		"optic":
			if n==9 and first: a._enter(HunterKiller.State.PURSUIT)
			if n>=39 and first and a.state==HunterKiller.State.PURSUIT:
				a._enter(HunterKiller.State.SUPPORT)
		"flame":
			if first and n==25: a.flamer._start_spray()
		"claw":
			move(.88 if n<19 else -.24,-.33 if n<33 else .31,n<17)
			if n<36: track(a,false)
			else: track(b,false,.0,0.,.09)
			if first and n in [27,58]: aug.script_fire()
			if first and n%6==0: print("CLAW ",n," ",aug.grabs," ",aug.throws)
		"sweep":
			move(.47,.22)
			btn("fire",n>=17 and n<40)
			if n<=40: track(a,false,.0,-2.81+alt*.04,.88)
			elif n<55: follow((a.body.chest_position()+b.body.chest_position())*.5,.105)
			if first and n==42: TimeControl.set_window(.37)
			if first and n==78: TimeControl.set_window(1.)
			if first and n>=40 and n<=77 and (n%2==0 or n==41): print("SKY ",n," ",aug._at," ",a.body.chest_position()," ",b.body.chest_position()," ",aug.path.struck.size())
		"ambush":
			a._cooldown=1.0
			if n==82 and first:
				TimeControl.set_window(.25)
				a._enter(HunterKiller.State.PURSUIT)
			if n==197 and first: TimeControl.set_window(.52)
		"bind":
			if first and n==5: p.clinch._start_struggle(a)
			if first:
				btn("fire",n in [18,37,54,61,68,73,77,81])
				if n in [18,37,54,68,77] and a.kit.disc.is_inside_tree():
					var at=a.kit.disc.global_position-rt*.128-sky*.049
					Fx._emit(&"sparks",at,(-rt+sky*.25+fw*.44).normalized(),Color(1,.64,.19),8,1.17)
		"motor":
			if first and n==12:
				a.dropkick(fw,155.,1.65,20.)
				Fx._emit(&"sparks",a.chest_position()-fw*.3,-fw,Color(1,.71,.18),22,2.)
			if first and n==53: a._enter(HunterKiller.State.PURSUIT)
			a._cooldown=.6
		"saw":
			if first and n==2: a._enter(HunterKiller.State.PURSUIT)
			move(.51 if n<13 else -.24,-.21 if n<25 else .0)
			if n<42: track(a,false,.0,.0,.18)
			if alt==2 and n==41 and first: p.clinch._start_struggle(a)
			if alt==2 and n>42: btn("fire",n%7==0)
		"speed":
			move(1. if n<56 else -.1,.16 if n<34 else -.33,true,n>=6 and n<15 or n>=39 and n<46,n>=28 and n<35 or n>=61 and n<70)
			track(a if n<34 else (b if n<58 else c),true,-.03,0.,.26)
			burst(n>=17 and n<=27 or n>=38 and n<49 or n>=64 and n<=79)
		"red":
			move(.83 if n<18 else -.54,.18 if n<23 else -.56,true,n>=5 and n<10,n>=23 and n<29)
			track(a if n<32 else b,true,0.,0.,.26)
			burst(n in [22,40,56])

# Apply camera moves and time changes after the gameplay update.
func post():
	if shot=="breach" and alt>=5:
		if n==63:TimeControl.set_window(.76)
		if n==67:TimeControl.set_window(1.)
		if alt in [7,8] and n>=24:
			if n==24:film()
			var pivot=a.global_position
			var muzzle=a.kit.left.mount_pose()*a.config.cannon.muzzle_point
			var blend_in=smoothstep(24.,68.,n)
			var eye=pivot-fw*(2.81-2.13*blend_in)-rt*(1.67-.44*blend_in)+sky*(2.49-.53*blend_in)
			var look=pivot+fw*(.68+2.6*blend_in)-rt*(.84+.03*blend_in)+sky*(1.71-.39*blend_in)
			frame(eye,look,31.+blend_in*7.,-6.+blend_in*7.)
			key.position=pivot-rt*1.32+sky*2.95
			key.light_color=Color(.7,.87,1.)
			key.light_energy=3.6
			edge.position=pivot+fw*1.4+rt*.86+sky*2.44
			edge.light_energy=7.

	if shot=="takeover" and alt in [2,3]:
		if n==106:cam.current=true
		if n>=106:
			var u=clampf((n-106.)/31.,0.,1.)
			var core=mark(-3.175,.973,0.)
			var dest=a.global_position
			var q=smoothstep(118.,135.,n)
			var target=core.lerp(dest,.46+.32*q)
			var eye=target+rt*(5.02-1.5*q)-fw*(.31+1.5*q)+sky*(1.31+.3*q)
			frame(eye,target+sky*(1.35+.66*q),67.-10.*q,4.-7.*q)
			key.light_cull_mask=1|(1<<19)
			edge.light_cull_mask=1|(1<<19)
	if shot=="takeover":
		key.light_energy=4.6+.55*sin(n*1.8)
		edge.light_energy=8.+.71*cos(n*.39)
		if alt==3 and n>=106:
			key.position=mark(-2.3,1.96,2.8)
			edge.position=mark(4.,1.23,2.72)
			edge.light_color=Color(.72,.88,1.)
			key.light_energy=7.
			edge.light_energy=5.8
	if shot=="scar" and n>=38:
		if n==38:film()
		var g=p.operative._arms._gun
		if g and g.is_inside_tree():
			var u=smoothstep(38.,65.,n)
			var v=smoothstep(60.,136.,n)
			var muzzle=g.to_global(Vector3(.6732,0.,0.))
			var az=lerp(-2.75,.83,u)+.37*v
			var at=g.global_position+g.global_basis.x*(.17+.064*v)
			var eye=at+(cos(az)*g.global_basis.x+sin(az)*g.global_basis.z)*(1.45-.46*v)+sky*(.23-.31*u+.19*v)
			frame(eye,at+sky*.027,42.-u*12.+3.*v,6.-8.*u)
			key.position=g.global_position+sky*.55+g.global_basis.z*.78+g.global_basis.x*.21
			key.light_cull_mask=1<<19
			key.light_color=Color(.67,.83,1.)
			key.light_energy=3.7
			edge.position=g.global_position+sky*.43-g.global_basis.z*.74
			edge.light_cull_mask=1<<19
			edge.light_color=Color(1.,.33,.105)
			edge.light_energy=6.7
			if g.get_node_or_null("slide"):print("BOLT ",n," ",g.get_node("slide").position," ",cam.unproject_position(muzzle))
	if shot in ["wall","spray"]:
		if n==14:film()
		if n>=14:
			var u=(n-14.)/84.
			if shot=="wall":frame(mark(.54+u*.94,-1.5+2.36*u,.93+.52*u),mark(3.45,.35,1.22+.22*u),35.+4*u,-3.+6*u)
			else:frame(mark(1.94+u*.58,-2.13+1.7*u,.93+.52*u),mark(3.64,.35,1.54-.18*u),35.+4*u,-3.+6*u)
			key.position=mark(1.7,1.35,2.2)
	if shot in ["wall","spray","reflex"] and n==1:
		for person in [a,b,c]: print("CAST ",person.global_position)
	if shot=="combo":
		var center=a.body.head_position()
		key.position=center-fw*1.42+rt*1.22+sky*.15
		key.light_color=Color(.87,.92,1.)
		key.omni_range=3.4
		key.light_energy=5.7
		edge.position=center+fw*.76-rt*1.1+sky*.38
		edge.light_color=Color(1.,.27,.048)
		edge.light_energy=7.5
		edge.omni_range=3.
	if shot=="plunge" and alt==4 and n>=30:
		a.visible=false
		p.camera().near=.78
	if shot=="ambush":
		var v=a.global_position
		var h=a.head_position()
		# The lens moves. The rig performs one continuous walk, brace, steam purge and push-off.
		if n<82:
			var u=n/82.
			frame(mark(1.2+4.75*u,1.24-2.54*u,.94-.51*u),v+sky*1.35+rt*(.86-.72*u),31.-u*1.4,-1.+u*2.)
		elif n<122:
			var u=(n-82)/40.
			frame(v-fw*(2.84-.82*u)+rt*(-1.65+u*.45)+sky*(1.06+.55*u),h-sky*(.29-.18*u),30.-u*3.,-3.+5.*u)
		elif n<167:
			var u=(n-122)/45.
			frame(v-fw*(.45+1.48*u)+rt*(2.54-1.0*u)+sky*(.32+.22*u),v+sky*(.77+.13*u),25.+u*4.,3.-4.*u)
		else:
			var u=(n-167)/44.
			frame(v-fw*(2.28+1.28*u)+rt*(1.17-u*1.3)+sky*(1.46-.89*u),h-sky*(.04+.48*u),23.+u*13.,-3.+u*3.)
		key.position=v-fw*1.8-rt*2.03+sky*2.29
		key.light_energy=4.8+smoothstep(140.,195.,n)*1.6
		edge.position=v+fw*.74+rt*1.6+sky*1.43
		edge.light_energy=7.4+smoothstep(107.,175.,n)*4.
		if n%5==0: print("MOVE ",n," ",a.rig.mode," ",a.rig._elapsed," ",v," ",h)
	if shot=="bind":
		key.light_energy=4.6+.55*sin(n*1.8)
		edge.light_energy=8.+.71*cos(n*.39)
		if alt==3 and n>=106:
			key.position=mark(-2.3,1.96,2.8)
			edge.position=mark(4.,1.23,2.72)
			edge.light_color=Color(.72,.88,1.)
			key.light_energy=7.
			edge.light_energy=5.8
		if n%5==0: print("BIND ",n," ",a.state," ",p.clinch.struggle_taps," ",a._pressure)

	if shot=="flame":
		var v=a.global_position
		var u=n/68.
		frame(v-fw*(2.18+1.7*u)+rt*(1.3+u*.8)+sky*(1.21-.61*u),v+sky*1.36-fw*(.18+1.34*u),24.+10.*u,5.-u*11.)
		key.position=v-fw*1.45+sky*2.14+rt*1.7
		edge.position=v+fw*.86+sky*1.84-rt*.96
	if shot=="skyline":
		var u=n/72.
		frame(mark(3.+20*u+5*u*u,-1.6+u*2.7,.35+.9*u+1.35*u*u),mark(21.+17*u,-.52+u,3.+2.3*u),61-u*16,9-14*u)
	if shot=="sweep":
		key.position=mark(12,-3,5.)
		edge.position=mark(16,1.5,6.)
		if n>=48:
			if n==48: film()
			var u=(n-48.)/54.
			frame(mark(10.1+4.65*u,-.83-7.*u,4.1+2.52*u),mark(16.36+2.*u,-4.-3.*u,5.75-u*.38),42.-8*u,-8.+u*16.)
	if shot=="motor":
		var v=a.global_position
		var dark=smoothstep(11.,32.,n)*(1.-smoothstep(47.,69.,n))
		var tilt=smoothstep(11.,31.,n)*(1.-smoothstep(43.,66.,n))
		a.rig.position.y=-.58*tilt
		a.rig.rotation.x+=tilt*.66
		var u=smoothstep(7.,81.,n)
		var head=a.head_position()
		frame(v-fw*(3.82-2.25*u)+rt*(2.05-2.53*u)+sky*(.85-.5*dark+.33*u),v.lerp(head,.62+.31*u)+sky*(.11-.22*tilt),35-11*u,7.-u*12.)
		edge.position=v+rt*1.38+sky*1.07+fw*1.
		key.position=v-fw*1.5-rt*1.32+sky*1.68
		key.light_energy=(4.4-4.1*dark)
		edge.light_energy=6.+2.3*cos(n*2.3)
		a.kit.coil.set_shader_parameter("charge",smoothstep(44.,75.,n))
		if n==29: Fx._emit(&"sparks",v-fw*.42+sky*.23,sky,Color(1,.55,.1),24,2.5)
		if n==51: a.kit.sound(&"hk09_saw",2.)
	if shot=="dog":
		var v=a.global_position
		var u=n/58.
		frame(v-fw*(4.9-u*3.38)+sky*(.21+.23*u)+rt*(1.34-u*1.94),v+sky*.53,22+u*13.,-6.+u*10.)
		key.position=v-fw*1.4+sky*2.1
		edge.position=v+rt*1.7+sky*1.55
	if shot=="optic":
		var v=a.global_position
		var u=n/74.
		var head=a.head_position()
		var low=smoothstep(2.,23.,n)
		var rise=smoothstep(24.,53.,n)
		frame(v-fw*(2.55-rise*1.5)+rt*(1.18-u*1.9)+sky*(.36+.95*rise),v.lerp(head,.34+.66*rise)+sky*(.12*(1.-rise)),30.-rise*7.,-8.+u*13.)
		edge.position=v+rt*1.15+sky*1.82
		edge.light_energy=7.5+2.5*sin(n*1.25)
		key.position=v-fw*1.3-rt*1.1+sky*1.7
		key.light_energy=4.2

	if TimeControl._hitstop_scale<1.:
		TimeControl._hitstop_until_ms=0
	if shot=="shield":
		key.position=mark(8.2,.22,2.33)
		key.light_energy=5.5
		key.omni_range=9.
		edge.position=mark(11.85,-.75,2.31)
		edge.light_color=Color(1,.54,.23)
		edge.light_energy=4.4
	if shot=="shield" and n>=41:
		if n==41: film()
		var u=clamp((n-41.)/48.,0,1.25)
		var v=mark(2.54+9.95*u-.97*u*u,.49*sin(u*6.-.9),2.37-1.86*u)
		frame(v,mark(6.1+9.8*u,1.08*cos(u*11.)*(1.-smoothstep(.2,.5,u)),1.27),53.-u*12.,-12.+19*u)
	if n%5==0:
		var who=a if is_instance_valid(a) else null
		print("FRAME ",n," p ",p.position," m ",p.move_state," a ",who.position if who else 0," ",who.alive if who else 0," v ",int(p.velocity.length())," f ",Engine.time_scale)
	if aug is FanShield and n==end-2: print("BANK ",aug.banks," struck ",aug.path.struck.size())
	if aug is Whip and n==end-2: print("CUT ",a.body.severed)
