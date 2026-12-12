"""FENRIR / SCAR-UH. First-person art for GRAFT, finished like a service SCAR-H.
From the project root with bpy 5.2, run python3 raw_assets/weapons/fenrir/build.py --
Use --preview for a quick studio render, --render for the exported game model.
--finish=<gunmetal|sage|fde|black> picks the colours (default gunmetal),
--out <path.gltf> writes or renders another copy, and --shots <dir> chooses
where the studio renders go (default /tmp).

Hand trace in the supplied photo's 1280 x 412 frame (muzzle left).
The source pixels stay outside the project. The foregrip and light give
way to a second shroud. A thin reflex arch replaces the large optic.
All depths, the alternate sight and the mechanical animation are invented.

Finish (owner, 2026-12-12: the materials of a service SCAR-H, no orange, no
wolf, nothing cartoony; then "not tan ... a more mineral dark tactical mil-sci
colour ... gunmetal and chrome ... sage or dark worn olive"): a gunmetal
ceramic coat on the aluminium upper with its edges worn to bare metal, the
glass-filled polymer lower and stock in a dark worn olive, phosphated black
steel for the barrel, muzzle brake, pins and magazine, black rubber on the
butt, a black-anodized optic and underbarrel.
The old orange is brushed stainless (the muzzle collar, the shell tube's
collar, the handle's tab) or black synthetic (the magazine's grip band, the
handle's grooves). Markings are small laser etches, not paint.
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
import bakeutil as bake
import hardsurface as hs

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
OUT = os.path.abspath(sys.argv[sys.argv.index("--out")+1] if "--out" in sys.argv else "assets/weapons/fenrir/fenrir.gltf")
SHOTS = sys.argv[sys.argv.index("--shots")+1] if "--shots" in sys.argv else "/tmp"
FINISH = next((a.split("=",1)[1] for a in sys.argv if a.startswith("--finish=")), "gunmetal")
P = 0.0009
X = lambda u: (780-u)*P
Z = lambda v: (155-v)*P
PI = math.pi
# Machined edges: the extrusions and mouldings of a service rifle, not pillows.
EDGE = .72
parts = ["body", "stock", "slide", "magazine", "glow"]
# Silhouettes picked directly in the photo. Use its landmarks for details too.
traces = {
    "upper": [(310,144),(316,113),(339,101),(895,101),(904,108),(903,165),
              (896,169),(589,169),(583,177),(360,177),(354,173),(317,173)],
    "lower": [(592,167),(892,167),(899,177),(896,210),(862,211),(851,225),
              (807,226),(798,222),(734,222),(726,229),(726,264),(614,245),
              (617,213),(616,197),(609,192),(594,192)],
    "cheek": [(921,104),(1050,119),(1094,129),(1090,159),(1086,164),(941,164),(925,156)],
    "neck": [(913,128),(1087,138),(1068,204),(1061,210),(904,210),(900,198)],
    "heel": [(1061,136),(1159,135),(1168,138),(1224,136),(1234,148),(1235,299),
             (1228,307),(1202,299),(1182,280),(1148,211),(1133,203),(1058,203)],
    "pad": [(1177,138),(1208,129),(1241,128),(1249,134),(1254,306),(1248,316),
            (1210,312),(1198,302),(1227,304),(1226,146),(1177,145)],
    "grip": [(803,225),(852,222),(856,250),(914,337),(912,342),(853,356),
             (845,352),(846,343),(820,299),(815,297),(818,288),(806,266)],
    "mag": [(625,235),(715,246),(716,358),(624,342)],
    "floor": [(620,341),(720,357),(718,367),(621,367)],
}
# Upper coat (colour, roughness, metalness, worn to), polymer (colour, worn to), etch colour.
FINISHES = {
    # Gunmetal ceramic over the aluminium; the polymer a dark, mineral olive gone pale where hands go.
    "gunmetal": ((.043,.046,.053),.42,.6,(.27,.27,.28), (.031,.036,.023),(.062,.066,.05), (.22,.22,.21)),
    "sage":     ((.043,.046,.053),.42,.6,(.27,.27,.28), (.085,.098,.068),(.13,.14,.11), (.24,.25,.23)),
    # FN flat dark earth: the anodized upper a touch warmer than the moulded lower.
    "fde":      ((.196,.150,.088),.54,.2,(.33,.30,.25), (.160,.124,.074),(.208,.161,.096), (.40,.37,.31)),
    "black":    ((.030,.031,.033),.54,.2,(.16,.16,.17), (.027,.028,.030),(.035,.036,.039), (.26,.26,.26)),
}
UPPER,ROUGH,METAL,BARE,LOWER,WORN,ETCH = FINISHES[FINISH]
anod = hs.material("Anodized", UPPER, ROUGH,METAL, wear=BARE, wear_rough=.3, brushed=.035,
                   bump_scale=1500,bump_strength=.025)
# Rail lugs are all edge: worn, every one of them would read bare.
anod_rail = hs.material("AnodRail", UPPER, ROUGH-.04,METAL, bump_scale=1500,bump_strength=.02)
poly = hs.material("Polymer", LOWER, .7,0, wear=WORN, wear_rough=.55,
                   bump_scale=2300,bump_strength=.09)
phos = hs.material("Phosphate", (.016,.016,.018), .6,.4, wear=(.075,.075,.08), wear_rough=.38, bump_scale=1100,bump_strength=.02)
blano = hs.material("BlackAnod", (.019,.02,.022), .58,.18, wear=(.1,.1,.105), wear_rough=.34)
rubber = hs.material("Rubber", (.016,.016,.018), .84,0, bump_scale=900,bump_strength=.18)
stain = hs.material("Stainless", (.56,.56,.58), .26,1, wear=(.72,.72,.74), wear_rough=.18, brushed=.06)
dark = hs.material("Void", (.003,.003,.004), .75,.1)
etch = hs.material("Etch", ETCH, .46,.45)
etch_dk = hs.material("EtchDark", (.2,.2,.21), .48,.4)
lamp_m = hs.material("Lamp", (.05,.4,.38), .3,0, emission=((.12,.87,.81),2.8))
fibre = hs.material("Fibre", (.3,1,.15), .3,0, emission=((.3,1,.12),2.8))
dot_m = hs.material("Dot", (1,.06,.03), .3,0, emission=((1,.06,.03),2.8))
mats = [anod,anod_rail,poly,phos,blano,rubber,stain,dark,etch,etch_dk,lamp_m,fibre,dot_m]


def finish(o,m,b):
    return hs.finish(o,m,b*P*EDGE,smooth=b>0)


def profile(points,w,m,b=1,y=0):
    pts = traces[points] if isinstance(points,str) else points
    return finish(hs.side_profile("plate", [(X(u),Z(v)) for u,v in pts],w*P,y*P),m,b)


def panel(u,v,l,h,w,m,b=1,y=0,c=0):
    if not c:
        return finish(hs.box("tile",(l*P,w*P,h*P),(X(u),y*P,Z(v))),m,b)
    a,d = l/2,h/2
    return profile([(u-a+c,v-d),(u+a-c,v-d),(u+a,v-d+c),(u+a,v+d-c),
                    (u+a-c,v+d),(u-a+c,v+d),(u-a,v+d-c),(u-a,v-d+c)],w,m,b,y)


def tube(a,b,v,r,m,edge=1.0,n=32,y=0):
    return finish(hs.cyl_x("tube",r*P,X(b),X(a),n,Z(v),y*P),m,edge)


def boss(u,v,y,r,w,m,b=.5,n=20):
    return finish(hs.cyl_y("boss",r*P,w*P,(X(u),y*P,Z(v)),n),m,b)


def fastener(u,v,y,r=5):
    boss(u,v,y,r,2.4,phos,.55)
    if high:
        boss(u,v,y+1,r*.73,1,phos,.25)
        boss(u,v,y+1.6,r*.43,.5,dark,0,6)


def mark(u,v,y,msg,size,col=None):
    hs.text("print",msg,P*size,(X(u),P*y,Z(v)),(PI/2,0,PI),col or etch,.00006)


def rail(u0,u1,v,y,side):
    """A Picatinny section on a flank: the neck, then the lugs standing off it."""
    panel((u0+u1)/2,v,u1-u0,17,4,anod_rail,.6,(y+2)*side)
    n = int((u1-u0-4)/14)
    lug = panel(u0+7,v,8,24,3.4,anod_rail,.45,(y+5.6)*side)
    hs.linear_array(lug,n,(-14*P,0,0))


def stock():
    profile("neck",53,poly,2.5)
    profile("heel",44,poly,3)
    profile("pad",51,rubber,2.5)
    profile("cheek",63,poly,3.5)
    panel(913,156,22,109,58,poly,2,c=4)
    for v in (119,192):
        panel(913,v,23,34,65,phos,2,c=4)
    # The fold latch and the length-of-pull button.
    panel(950,135,32,30,4,poly,2,32,5)
    panel(950,135,24,22,4,phos,2,34,4)
    panel(1199,187,53,30,4,poly,1.5,22,7)
    panel(1202,186,34,20,4,rubber,2,24,4)
    for i in range(9):
        panel(1158+i*5,214+i*9,25,5,48,poly,.9)
    for u,v,y in [(1073,154,31),(1220,216,22),(914,118,32),(914,192,32)]:
        fastener(u,v,y)
    if high:
        for j in range(13):
            panel(1240,147+j*12,15,3,52,rubber,.4)


def magazine():
    # Stamped steel, phosphated black, with a rubber grip band low on the body.
    profile("mag",43,phos,2.5)
    profile("floor",50,phos,2)
    for s in (-1,1):
        for i in range(3):
            panel(640+i*29,295+i*5,18,85,3,phos,1,21*s,4)
            panel(642+i*29,296+i*5,14,81,3,phos,1,22*s,3)
    profile([(622,321),(718,337),(718,347),(622,331)],49,rubber,.75)
    if high:
        for i in range(4):
            boss(627.5,268+i*12,22,2,1,dark,0,12)


def furniture():
    profile("lower",45,poly,2.5)
    profile("grip",36,poly,3.5)
    profile([(819,265),(844,256),(853,260),(904,335),(864,346)],39,poly,3)
    for i in range(10):
        u,v = 829+i*4.6,277+i*7
        profile([(u,v),(u+26,v-11),(u+29,v-7),(u+3,v+4)],40,poly,.4)
    profile([(719,212),(737,218),(731,228),(731,254),(737,260),(800,261),
             (807,253),(811,266),(721,266)],19,poly,1.8)
    profile([(766,219),(782,218),(788,230),(788,243),(781,258),(775,258),
             (781,241),(779,231)],10,phos,1)
    profile([(610,231),(730,250),(730,264),(611,245)],52,poly,2)
    profile([(617,181),(698,181),(712,205),(709,238),(629,225),(629,199)],2,poly,1,22.6)
    mark(631,204,23.8,"SCAR-UH",10.5)
    mark(631,216,23.8,"CAL .50 BEOWULF",7)
    for u,v in [(620,180),(780,213),(822,179),(748,198)]:
        fastener(u,v,22.6)
    boss(804,194,23,11,6,phos)
    panel(815,194,30,8,6,phos,1,27,3)
    panel(731,199,28,31,7,phos,1,23,4)
    panel(736,199,25,13,6,phos,1,28,3)
    if high:
        for i in range(6):
            panel(727+3*i,199,1,9,1,dark,.2,31)
        mark(788,182,22.8,"S   1   A",7)


def jacket():
    profile("upper",55,anod,3)
    panel(616,103,567,10,43,anod,1.5)
    tooth = panel(345,96,10,7,42,anod_rail,.7)
    hs.linear_array(tooth, 39, (-14*P,0,0))
    for side in (-1,1):
        # The charging handle's channel.
        panel(634,121,211,21,4,anod,1,28*side,7)
        panel(634,121,206,16,3,dark,.6,30*side,6)
        # Accessory rails at three and nine o'clock.
        rail(356,520,154,27.5,side)
        for u,v in [(378,108),(669,149),(844,151),(875,151),(890,151)]:
            fastener(u,v,28*side,5.5)
        for v in (124,166):
            fastener(344,v,32.5*side,4.5)
    panel(574,151,73,21,6,phos,2,29,8)
    for u in (557,574,591):
        fastener(u,151,32)
    for u in (331,344):
        panel(u,145,10,63,65,phos,1.5,c=3)
    if high:
        mark(845,129,27.7,"UH  0417",7.5)
    tube(153,331,155,13,phos)
    for u,r,w,m in [(300,19,19,phos),(265,14,21,phos),(173,16,27,phos),(155,20,14,phos),
                    (144,21,9,phos),(33,19,17,phos),(32,14,2,dark)]:
        tube(u,u+w,155,r,m,.8)
    # The brake: four ports cut through each flank.
    brake = hs.cyl_x("brake",21*P,X(144),X(49),32,Z(155))
    for i in range(4):
        port = hs.box("port",(11*P,50*P,15*P),(X(65+i*20),0,Z(155)))
        port.data.materials.append(dark)
        hs.cut(brake,port).material_mode = "TRANSFER"
    finish(brake,phos,.8)
    tube(129,139,155,22,stain,.8)


def slide():
    # Visible from the hip. The black track stays behind as this whole block moves.
    for side in (1,-1):
        panel(585,121,100,15,6,stain,1,32*side,4)
        for i in range(5):
            panel(598+i*6,121,2,11,1,dark,0,35.3*side)
    boss(551,121,44,10,22,phos,1)
    panel(548,121,35,24,27,rubber,2.5,64,6)
    panel(548,121,26,17,6,phos,1.5,77,4)
    for i in range(4):
        panel(541+i*5,121,2,13,1,dark,0,80.1)
    panel(547,121,4,13,19,stain,.4,66).location.z += 12*P


def under():
    panel(471,181,221,14,48,phos,2)
    profile([(325,177),(552,177),(584,193),(577,220),(551,233),(321,233),
             (308,219),(308,194)],52,blano,3)
    panel(435,205,175,44,55,blano,2,c=8)
    for side in (-1,1):
        panel(429,205,137,28,3,phos,1.6,28*side,5)
        for i in range(7):
            u = 368+i*17
            profile([(u,195),(u+9,195),(u+15.8,215),(u+6.8,215)],1,dark,0,29.6*side)
        for u in (342,538):
            fastener(u,207,26.6)
    mark(317,212,26.7,"10 GA",7,etch_dk)
    tube(237,332,205,21,phos)
    tube(243,261,205,24,blano)
    tube(238,245,205,23,stain)
    tube(236,238,205,17,dark,0)
    tube(286,316,205,24,rubber)
    panel(269,182,24,24,30,phos,2)
    # Offset wing. The bead is at (u=351, v=95, depth=67) in this projection.
    wing = [(23,133),(27,108),(49,108),(58,101),(65,105),(57,119),(42,127)]
    finish(hs.section("wing",[(y*P,Z(v)) for y,v in wing],X(362),X(340)),blano,1.5)
    finish(hs.cyl_between("post",(X(351),54*P,Z(107)),(X(351),67*P,Z(95)),4*P,16),phos,.45)
    tube(343,360,95,4.4,phos,.4,24,67)
    tube(359,362,95,3.2,fibre,.2,24,67)


def sight():
    panel(736,86,119,18,63,blano,2,c=4)
    panel(739,76,99,14,68,blano,2,c=3)
    panel(734,68,88,5,58,rubber,1)
    panel(766,67,28,8,27,blano,1.5)
    # Long, thin chamfers keep the sky visible through the arch.
    arch = [(-34,74),(-34,28),(-26,16),(-18,12),(18,12),(26,16),(34,28),
            (34,74),(29,74),(29,30),(23,20),(17,17),(-17,17),(-23,20),(-29,30),(-29,74)]
    def hoop(shape,near,far,m,b):
        finish(hs.section("hood",[(y*P,Z(v)) for y,v in shape],X(far),X(near)),m,b)
    hoop(arch,686,708,blano,1.1)
    for s in (-1,1):
        panel(705,64,35,17,7,blano,1,32*s,4)
        boss(704,64,36*s,8,6,phos,1)
        fastener(704,64,39*s)
        panel(738,79,37,12,3,rubber,.6,35*s,4)
        panel(782,78,9,14,11,phos,.9,23*s)
        tube(786,788,78,3,phos,.3,12,23*s)
    mark(748,90,31.7,"VX1",5,etch_dk)
    panel(793,85,6,10,14,rubber,.5,-20)


def lamp():
    panel(797,85,2,4,10,lamp_m,.4,-20)
    panel(764,78,10,5,2,lamp_m,.3,35)


def build(detail):
    global high
    high = detail == hs.HIGH
    hs.set_detail(detail)
    objects = []
    for i,builders in enumerate(((jacket,furniture,under,sight),(stock,),(slide,),(magazine,),(lamp,))):
        for builder in builders:
            builder()
        ob = hs.join_parts("piece")
        tag = ob.data.attributes.new("part_id","INT","FACE")
        tag.data.foreach_set("value",[i]*len(ob.data.polygons))
        ob.location.y += i*.24
        objects.append(ob)
    hs.PARTS.extend(objects)
    ob = hs.join_parts(detail["name"])
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    print("Fenrir",detail["name"],bake.tri_count(ob),"tris",flush=True)
    return ob


def split(low):
    out = []
    for i,name in enumerate(parts):
        o = low.copy()
        o.data = low.data.copy()
        o.name = name
        hs.link(o)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        layer = bm.faces.layers.int["part_id"]
        bmesh.ops.delete(bm,geom=[f for f in bm.faces if f[layer]!=i],context="FACES")
        bm.to_mesh(o.data)
        bm.free()
        o.data.attributes.remove(o.data.attributes["part_id"])
        o.location.y -= i*.24
        out.append(o)
    bpy.data.objects.remove(low,do_unlink=True)
    # In-game glass and reticle have their own unlit / transparent overrides.
    lens = [(-30,68),(-30,29),(-24,19),(-17,16),(17,16),(24,19),(30,29),(30,68)]
    glass = hs.section("lens",[(y*P,Z(v)) for y,v in lens],X(697),X(696))
    dot = hs.cyl_x("reticle",1.28*P,X(699),X(698),z=Z(43),verts=20,fixed=True)
    glass.data.materials.append(blano)
    dot.data.materials.append(dot_m)
    out.extend([glass,dot])
    bpy.ops.object.select_all(action="DESELECT")
    for ob in out:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = out[0]
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    return out


def studio(quick):
    for ob in scene.objects:
        if ob.name in ("lens","reticle"):
            ob.hide_render = True
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 5 if quick else 32
    scene.cycles.use_denoising = True
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.world = bpy.data.worlds.new("studio")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.05,.067,.09,1)
    aim = Vector((.126,0,-.046))
    for p,power,size,sy,col in [((.4,1,1.1),68,1.6,.5,(.88,.94,1)), ((0,-.6,.6),90,1.6,.23,(.61,.8,1)),
                                ((-.9,.4,.18),20,.8,.25,(1,.68,.38)),((1.1,.45,-.28),24,.7,.3,(1,.81,.6)),
                                ((-.1,1,-.4),15,1.4,.1,(.6,.69,.8))]:
        ld = bpy.data.lights.new("strip","AREA")
        ld.shape,ld.energy,ld.size,ld.size_y,ld.color = "RECTANGLE",power*.52,size,sy,col
        light = hs.link(bpy.data.objects.new("strip",ld))
        light.location = p
        light.rotation_euler = (aim-Vector(p)).to_track_quat("-Z","Y").to_euler()
    cam = hs.link(bpy.data.objects.new("studio",bpy.data.cameras.new("studio")))
    scene.camera = cam
    scene.render.resolution_percentage = 65 if quick else 100
    tag = "fenrir_" if FINISH=="gunmetal" else "fenrir_"+FINISH+"_"
    for key,pos,target,ortho,width,height in [
            ("side",(.126,2,-.0459),(.126,0,-.0459),1280*P,1920,618),
            ("beauty",(1.31,1.55,.44),(.24,0,-.045),0,1920,880),
            ("detail",(-.47,.62,.202),(.057,0,.023),0,1600,900)]:
        cam.data.type = "ORTHO" if ortho else "PERSP"
        if ortho:
            cam.data.ortho_scale = ortho
        cam.data.lens = 68 if key=="beauty" else 55
        cam.location = pos
        cam.rotation_euler = (Vector(target)-Vector(pos)).to_track_quat("-Z","Y").to_euler()
        scene.render.resolution_x,scene.render.resolution_y = width,height
        scene.render.filepath = os.path.join(SHOTS,tag+key+".png")
        bpy.ops.render.render(write_still=True)


if "--render" in sys.argv:
    bpy.ops.import_scene.gltf(filepath=OUT)
    studio(False)
elif "--preview" in sys.argv:
    split(build(hs.LOW))
    studio(True)
else:
    hi = build(hs.HIGH)
    lo = build(hs.LOW)
    bake.unwrap(lo,boost={"Anodized":1.3,"Polymer":1.2,"Phosphate":1.1,"BlackAnod":1.15,"Stainless":1.2,
                          "Void":.45,"Rubber":.8,"AnodRail":1.1},
                angle_deg=38,margin=.0016)
    tex = bake.bake_textures(hi,lo,mats,2048,os.path.join(os.path.dirname(OUT),"textures"),
                             "fenrir",cage=.0012,ray=.004,grime=.4)
    bpy.data.objects.remove(hi,do_unlink=True)
    bake.apply_baked_material(lo,tex,"fenrir",emission_strength=2.5)
    meshes = split(lo)
    for mesh in meshes:
        mesh.modifiers.new("export_faces","TRIANGULATE")
    bake.export_gltf_many(meshes,OUT)
