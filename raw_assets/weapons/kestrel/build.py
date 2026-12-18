"""AMR-50 Kestrel. Original heavy short-recoil rifle for GRAFT.
From the project root with bpy 5.2, run python raw_assets/weapons/kestrel/build.py --
Use --preview for quick unbaked plates or --render for the exported model.
All design coordinates in mm, +X forward, +Y visible flank, Z up.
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
OUT = os.path.abspath("assets/weapons/kestrel/kestrel.gltf")
SHOTS = sys.argv[sys.argv.index("--shots")+1] if "--shots" in sys.argv else "screenshots"
P = .001
PI = math.pi

# Cool ceramic over alloy, green-grey impact mouldings, exposed bright piston rods.
coat = hs.material("Ceramic", (.072,.086,.095), .43,.58, wear=(.31,.32,.33),
                   wear_rough=.3, brushed=.035, bump_scale=1300, bump_strength=.025)
sage = hs.material("Composite", (.062,.076,.063), .65,.1, wear=(.145,.16,.14),
                   wear_rough=.52, bump_scale=1900, bump_strength=.08)
rail = hs.material("Rail", (.034,.039,.044), .48,.55, brushed=.04)
steel = hs.material("Parkerized", (.023,.026,.031), .53,.48, wear=(.105,.115,.12), wear_rough=.31)
black = hs.material("Anodized", (.018,.021,.024), .43,.3, wear=(.068,.074,.082), wear_rough=.33)
boot = hs.material("Boot", (.012,.014,.016), .84,0, bump_scale=1100, bump_strength=.11)
bare = hs.material("Chrome", (.46,.49,.52), .26,1, brushed=.055)
bronze = hs.material("Nitride", (.22,.153,.078), .31,.82, brushed=.03)
void = hs.material("Recess", (.003,.004,.005), .77,.03)
glass = hs.material("Coating", (.009,.066,.074), .15,.65)
etch = hs.material("Etch", (.45,.48,.45), .51,.24)
led = hs.material("Fibre", (.034,.29,.24), .32,.1, emission=((.10,.74,.58),1.3))
badge = hs.material("Badge", (.025,.032,.035), .45,.38, brushed=.03)
mats = [badge,coat,sage,rail,steel,black,boot,bare,bronze,void,glass,etch,led]


def finish(o, m, bevel):
    # Bake the small edge breaks into the normal map.
    if not high and bevel <= .62:
        return hs.finish(o, m, 0, smooth=False)
    return hs.finish(o, m, bevel*P, smooth=bevel>0)


def plate(outline, width, m, b=1, y=0):
    return finish(hs.side_profile("plate", [(x*P,z*P) for x,z in outline], width*P, y*P),m,b)


def pad(x,z,l,h,w,m,b=1,y=0,c=0):
    if c:
        a,d = l/2,h/2
        return plate([(x-a+c,z-d),(x+a-c,z-d),(x+a,z-d+c),(x+a,z+d-c),
                      (x+a-c,z+d),(x-a+c,z+d),(x-a,z+d-c),(x-a,z-d+c)],w,m,b,y)
    return finish(hs.box("pad",(l*P,w*P,h*P),(x*P,y*P,z*P)),m,b)


def tube(x0,x1,r,m,b=.65,z=0,y=0,n=32):
    return finish(hs.cyl_x("tube", r*P, x0*P,x1*P,n,z*P,y*P),m,b)


def boss(x,z,y,r,w,m,b=.5,n=24):
    return finish(hs.cyl_y("boss",r*P,w*P,(x*P,y*P,z*P),n),m,b)


def pin(x,z,y,r=5):
    boss(x,z,y,r,2.6,steel,.55,16)
    if high:
        boss(x,z,y+1.35,r*.68,.35,bare,.08,16)
        boss(x,z,y+1.56,r*.48,.28,void,0,6)


def label(x,z,y,msg,size):
    hs.text("laser",msg,P*size,(x*P,y*P,z*P),(PI/2,0,PI),etch,.00007)


def repeat(ob,n,step):
    hs.linear_array(ob,n,tuple(P*v for v in step))


def stock():
    # Soft cheek rest over twin buffer rails, floating heel, sling socket.
    pad(-221,0,238,73,57,coat,3,c=10)
    plate([(-372,30),(-309,30),(-263,-16),(-133,-16),(-134,-44),
           (-295,-44),(-336,-103),(-375,-103)],60,sage,3)
    plate([(-336,32),(-307,52),(-152,52),(-130,35),(-130,12),(-318,12)],69,boot,4)
    pad(-382,-35,33,161,66,boot,4,c=10)
    repeat(pad(-394,-96,14,6,63,boot,.8),11,(0,0,12))
    for s in (-1,1):
        pad(-231,-9,167,21,4,black,1,s*30,6)
        tube(-300,-161,5.5,bare,.6,-9,32*s,20)
        tube(-232,-156,9,steel,.7,-9,32*s,20)
        tube(-237,-231,9.5,bronze,.5,-9,32*s,20)
        pad(-301,-8,20,34,16,coat,1.3,32*s,4)
        boss(-350,-41,s*30,13,6,steel)
        boss(-350,-41,s*33,8,2,void)
    pin(-302,-9,40)
    pin(-140,-26,30)
    pad(-321,-60,15,31,6,steel,1,30,5)


def receiver():
    # Deep folded channel over the open trigger bow. Match the Saiga grip frame.
    plate([(-143,32),(-129,42),(225,42),(245,30),(245,-30),(207,-51),
           (54,-51),(38,-39),(-92,-39),(-116,-31),(-143,-31)],63,coat,3)
    plate([(-94,-29),(212,-29),(212,-56),(184,-83),(53,-79),(46,-56),
           (-81,-56)],50,sage,2)
    plate([(-71,-46),(-24,-46),(-53,-160),(-98,-154),(-96,-146)],32,sage,3)
    plate([(-65,-76),(-37,-83),(-56,-151),(-88,-144)],36,boot,2)
    for i in range(7):
        x,z = -69-i*2.5,-85-i*9
        plate([(x,z),(x+33,z-7),(x+32,z-10),(x-1,z-3)],37,boot,.35)
    plate([(-37,-86),(34,-86),(40,-80),(40,-52),(50,-52),(50,-86),
           (42,-94),(-40,-94)],20,steel,1.4)
    plate([(-15,-52),(2,-52),(-4,-65),(-3,-74),(3,-81),(-6,-79),(-12,-67)],10,steel,.8)
    pad(125,-76,144,18,61,sage,1.8,c=4)
    # Faceted shoulder plates, deep slide race, latch and safety lever.
    for s in (-1,1):
        pad(50,14,352,30,4,steel,1,32*s,8)
        pad(42,14,321,20,2,void,.5,34*s,6)
        plate([(-125,38),(206,38),(222,30),(-112,30)],4,rail,.6,32*s)
        pad(105,-15,234,27,4,coat,1,32*s,6)
        pad(120,-49,128,38,5,sage,1,26*s,7)
        pad(117,-55,101,26,3,badge,.8,32*s,4)
        boss(-59,-24,33*s,13,7,steel)
        plate([(-66,-20),(-54,-26),(-89,-38),(-93,-31)],6,black,.8,38*s)
    for x,z,y in [(-121,-16,32),(-19,-17,32),(6,-16,35),(196,-16,35),
                  (213,14,35),(179,-56,29),(62,-56,29)]:
        pin(x,z,y,6)
    pad(42,-48,19,28,14,steel,1.5,28,5)
    pad(34,-44,30,13,8,black,1,36,3)
    pad(58,-15,57,10,2,void,.4,35,3)
    pad(78,-15,10,5,1,led,.2,36)
    if high:
        repeat(pad(24,-44,1,10,1,rail,.1,40),6,(4,0,0))
        repeat(pad(37,-15,2,6,1,etch,.1,36),7,(3,0,0))
        label(160,-55,33.56,"AMR-50   KESTREL",10.8)
        label(160,-65,33.56,"12.7 x 99     N  441-70",7.6)
        label(173,-19,34.1,"GFT    21   07528",8)
        label(-41,-8,31.55,"S     1",8)
    # One long rail interrupted by a pair of bridges over the handguard.
    pad(130,44,505,9,36,steel,1.2)
    repeat(pad(-116,51,9,7,43,rail,.6),33,(15,0,0))


def magazine():
    plate([(59,-53),(186,-53),(203,-198),(69,-189)],50,steel,2.5)
    plate([(64,-180),(205,-189),(208,-204),(66,-196)],56,black,1.5)
    for s in (-1,1):
        for i in range(4):
            x = 74+i*29
            plate([(x,-91),(x+17,-91),(x+25,-176),(x+7,-174)],4,steel,1.4,25*s)
    plate([(65,-158),(200,-167),(202,-179),(65,-171)],57,boot,1)
    if high:
        for i in range(5):
            boss(181+i*1.3,-100-i*13,27,3,.65,void,0,14)
        label(119,-168,28.6,"50",7)


def slide():
    for s in (-1,1):
        pad(122,14,153,18,5,rail,.7,s*36,4)
        pad(162,14,56,16,3,bare,.6,s*39,3)
        repeat(pad(63,14,3,13,2,black,.2,s*39),7,(7,0,0))
    boss(118,14,49,10,25,steel,1)
    pad(116,14,43,26,32,black,2,72,6)
    pad(116,14,34,19,3,rail,1,88,5)
    repeat(pad(104,14,2,12,2,void,.3,90),5,(6,0,0))
    pad(129,27,6,1,25,bare,.15,72)


def cage():
    # See-through lattice around the recoil assembly. The ports are open even on LOW.
    pad(453,33,463,14,53,coat,1.8,c=5)
    pad(451,-35,462,17,54,steel,1.7,c=6)
    for x,l in [(240,38),(383,26),(642,33),(679,18)]:
        pad(x,0,l,87,68,steel,2,c=7)
        pad(x,0,l-7,68,72,coat,1.4,c=4)
        for z in (-22,22):
            pin(x,z,36)
    for s in (-1,1):
        pad(459,23,435,12,7,coat,1,28*s)
        pad(460,-24,431,13,7,coat,1,28*s)
        # Twin piston covers with windows between diagonal webs.
        for x in (261,315,398,455,512,569):
            plate([(x,-22),(x+14,-22),(x+37,22),(x+23,22)],7,coat,1.1,28*s)
        tube(375,642,7.5,bare,.4,-29,36*s,20)
        tube(388,462,11,steel,.7,-29,36*s,24)
        tube(462,473,11.5,bronze,.65,-29,36*s,24)
        tube(577,635,11,steel,.65,-29,36*s,24)
        for x in (418,594):
            pad(x,-24,19,37,25,sage,1.5,34*s,6)
            if s==1:
                pin(x,-20,47)
    # Hand scallop below the cooling jacket, grippy transverse ribs.
    pad(305,-47,121,24,47,sage,2,c=9)
    repeat(pad(261,-59,6,5,47,boot,.7),9,(11,0,0))
    pad(563,41,207,6,38,rail,.8)
    repeat(pad(466,47,8,6,45,rail,.4),14,(15,0,0))
    # Bipod folds toward the muzzle. Paired feet, detents and extension collars.
    pad(651,-42,63,32,77,steel,2,c=9)
    for s in (-1,1):
        y = 43*s
        boss(648,-44,y,22,19,coat,1)
        boss(648,-44,y*1.25,15,6,black,.7,16)
        boss(648,-44,y*1.34,8,4,bare,.6,12)
        boss(648,-44,y*1.4,5,1,void,0,8)
        pad(680,-47,56,24,21,steel,1.5,y,6)
        tube(688,833,11,steel,.7,-47,y,20)
        tube(820,843,13,black,.7,-47,y,20)
        tube(840,914,8,rail,.5,-47,y,16)
        tube(903,918,11,coat,.8,-47,y,20)
        pad(927,-47,24,38,33,boot,2,y,6)
        if high:
            repeat(tube(823,825,13.5,rail,.2,-47,y,20),4,(5,0,0))
            repeat(pad(939,-60,3,3,30,boot,.25,y),5,(0,0,6.5))


def barrel():
    tube(206,726,19,steel,.8)
    tube(691,751,23,rail,1)
    tube(713,725,24,bare,.8)
    tube(728,736,24,bronze,.5)
    tube(747,1006,16.5,steel,.9)
    flute = pad(867,16,218,2,4,rail,.35)
    hs.radial_array(flute,10,.867)
    tube(978,1008,21,rail,1)
    tube(996,1002,22,bare,.7)
    # Arrowhead brake. Slanted baffles stand on either side of a clear axial tunnel.
    for s in (-1,1):
        plate([(1000,20*s),(1022,31*s),(1128,31*s),(1128,19*s),(1002,15*s)],74,steel,1.5)
        pad(1059,26*s,88,11,79,rail,1,c=4)
    for x in (1019,1065,1111):
        baffle = hs.side_profile("baffle",[(a*P,b*P) for a,b in
                                 [(x-14,-23),(x+5,-23),(x+15,23),(x-5,23)]],.071)
        hs.cut(baffle,hs.cyl_x("bore",.0095,.98,1.15,32))
        finish(baffle,steel,1.1)
    tube(1005,1015,11,void,.3)
    for x in (1024,1076,1115):
        pin(x,26,39,3.6)


def optic():
    # Six-power fixed optic with diving objective hood and protected saddle.
    z = 103
    pad(24,58,264,15,54,black,1.3,c=4)
    for x in (-60,91):
        pad(x,71,41,30,43,steel,1.4,c=8)
        tube(x-16,x+16,27,black,1,z,n=48)
        pad(x,z,34,9,65,steel,1.2,c=3)
        boss(x,61,29,10,12,steel,1,12)
        pin(x,61,35)
        for s in (-1,1):
            for dx in (-9,9):
                stud = hs.cyl_z("stud",.0035,.003,((x+dx)*P,28*s*P,.108),16)
                finish(stud,rail,.3)
    tube(-112,153,20,black,.7,z,n=52)
    # A flared, deeply recessed ocular and a light trap. Keep rings round at arm's length.
    shell = hs.lathe_x("ocular",[(x*P,r*P) for x,r in
          [(-182,26),(-180,34),(-173,36),(-117,36),(-92,21)]],72)
    shell.location.z = z*P
    finish(shell,black,.75)
    for x0,x1,r,m in [(-182,-172,39,boot),(-174,-165,37,steel),
                      (-164,-161,37,bronze),(-159,-135,38,black),(-133,-126,37,rail),
                      (-119,-112,33,steel),(-99,-92,24,rail)]:
        tube(x0,x1,r,m,.65,z,n=72)
    # Lip machined back around coated glass.
    lip = hs.cyl_x("hood",.038,-.197,-.181,72,.103)
    hs.cut(lip,hs.cyl_x("recess",.030,-.2,-.180,72,.103))
    finish(lip,boot,.82)
    tube(-184,-181,30,rail,.4,z,n=72)
    tube(-185,-183,27,void,.3,z,n=72)
    tube(-186,-184,25,glass,.25,z,n=72)
    hs.radial_array(pad(-147,142,21,3,4,boot,.4),32,-.147,(0,.103))
    pad(-146,146,15,12,10,steel,1,c=3)
    pad(-146,152,4,1,8,etch,.1)
    bell = hs.lathe_x("bell",[(x*P,r*P) for x,r in
              [(119,20),(135,21),(184,39),(260,39),(263,37)]],64)
    bell.location.z = z*P
    finish(bell,black,.8)
    for a,b,r,m in [(135,142,24,rail),(182,191,40,steel),(196,200,40,bronze),
                    (247,268,41,boot),(267,269,35,rail),(268,270,32,glass)]:
        tube(a,b,r,m,.6,z,n=64)
    # Dial stack, witness marks, recessed screws and a side-mounted range module.
    pad(20,z,63,51,52,black,2,c=10)
    for h,d,r,m in [(131,10,24,steel),(137,4,22,bare),(148,19,26,black),(158,4,22,rail),(161,2,12,steel)]:
        finish(hs.cyl_z("elevation",r*P,d*P,(.020,0,h*P),48),m,.6)
    for y,w,r,m in [(29,9,24,steel),(36,7,22,rail),(47,18,24,black),(57,4,20,rail),(60,3,15,steel)]:
        boss(20,z,y,r,w,m,.7,48)
    pad(20,z,22,3,1,void,.2,62)
    for i in range(24):
        a = i*PI/12
        if high or i%2==0:
            finish(hs.box("knurl",(.0035,.003,.012),
                          (.020+.026*math.sin(a),.026*math.cos(a),.149),(0,0,-a)),rail,.35)
        if high:
            finish(hs.box("tick",(.001,.011,.002),
                          (.020+.024*math.sin(a),.047,.103+.024*math.cos(a)),(0,a,0)),etch,.1)
            finish(hs.cyl_z("zero",.0008,.0006,((20+17*math.sin(a))*P,17*math.cos(a)*P,.1601),8),etch,0)
    pad(179,86,124,44,38,coat,2,40,8)
    pad(182,86,90,29,3,badge,1,59,4)
    label(219,87,60.57,"LRF   /   6 x 64",12)
    label(218,77,60.57,"CLASS  1",8)
    pin(128,85,59,4)
    pin(234,85,59,4)
    tube(233,259,15,steel,.8,86,44,36)
    tube(258,260,11,glass,.3,86,44,36)
    pad(116,86,6,23,22,black,.7,42,2)
    pad(112,86,2,4,14,led,.2,42)


parts = {"body":(receiver,cage), "stock":(stock,), "slide":(slide,),
         "bolt":(barrel,), "magazine":(magazine,), "optic":(optic,)}


def build(detail):
    # Explode moving pieces before projection to keep their shadows off one another.
    global high
    high = detail == hs.HIGH
    hs.set_detail(detail)
    objects = []
    for i,builders in enumerate(parts.values()):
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
    print("Kestrel",detail["name"],bake.tri_count(ob),"tris",flush=True)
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
    for ob in out:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = out[0]
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    return out

def studio(quick):
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 3 if quick else 7
    scene.cycles.use_denoising = True
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.world = bpy.data.worlds.new("studio")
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
    tag = "kestrel_"
    for key,pos,target,ortho,width,height in [
            ("side",(.364,2,-.019),(.364,0,-.019),1.61,2000,562),
            ("beauty",(2.29,1.93,.68),(.47,0,-.017),0,1920,860),
            ("detail",(-.40,.60,.235),(.061,0,.026),0,1600,900)]:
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
    bake.unwrap(lo,boost={"Badge":5.0,"Ceramic":1.2,"Anodized":1.55,"Parkerized":1.1,"Coating":1.4,
                          "Recess":.5,"Boot":.9,"Rail":1.05},angle_deg=38,margin=.0015)
    tex = bake.bake_textures(hi,lo,mats,2048,os.path.join(os.path.dirname(OUT),"textures"),
                             "kestrel",cage=.0012,ray=.004,grime=.38)
    bpy.data.objects.remove(hi,do_unlink=True)
    bake.apply_baked_material(lo,tex,"kestrel")
    meshes = split(lo)
    for mesh in meshes:
        mesh.modifiers.new("export_faces","TRIANGULATE")
    bake.export_gltf_many(meshes,OUT)
