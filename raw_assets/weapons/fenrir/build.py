"""FENRIR / SCAR-UH. Original first-person art for GRAFT.
From the project root with bpy 5.2, run python3 raw_assets/weapons/fenrir/build.py --
Use --preview for a quick studio render, --render for the exported game model.

Hand trace in the supplied photo's 1280 x 412 frame (muzzle left).
The source pixels stay outside the project. The foregrip and light give
way to a second shroud. A thin reflex arch replaces the large optic.
All depths, the alternate sight and the mechanical animation are invented.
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
OUT = os.path.abspath("assets/weapons/fenrir/fenrir.gltf")
P = 0.0009
X = lambda u: (780-u)*P
Z = lambda v: (155-v)*P
PI = math.pi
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
slate = hs.material("Storm", (.122,.158,.202), .41,.53, wear=(.26,.32,.39), brushed=.055,
                    bump_scale=1250,bump_strength=.04)
blue = hs.material("Carbon", (.046,.062,.085), .46,.38, wear=(.115,.15,.20), bump_scale=970,bump_strength=.06)
blk = hs.material("Rubber", (.012,.016,.021), .66,.04, wear=(.061,.071,.08),bump_scale=1900,bump_strength=.17)
steel = hs.material("Blued", (.043,.052,.065), .32,.87, wear=(.18,.20,.23),brushed=.09)
bright = hs.material("Nickel", (.32,.355,.39), .28,.83,wear=(.69,.74,.78),brushed=.09)
dark = hs.material("Void", (.003,.005,.008), .7,.1)
gold = hs.material("Ochre", (.94,.235,.019), .36,.28, wear=(.9,.28,.04),bump_scale=700,bump_strength=.05)
bone = hs.material("Ivory", (.76,.8,.76), .5,.1)
ice = hs.material("Bead", (1,.38,.024), .3,.08, emission=((1,.23,.018),2.8))
mats = [slate,blue,blk,steel,bright,dark,gold,bone,ice]


def finish(o,m,b):
    return hs.finish(o,m,b*P,smooth=b>0)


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
    boss(u,v,y,r,2.4,steel,.55)
    if high:
        boss(u,v,y+1,r*.73,1,bright,.25)
        boss(u,v,y+1.6,r*.43,.5,dark,0,6)


def mark(u,v,y,msg,size,col=bone):
    hs.text("print",msg,P*size,(X(u),P*y,Z(v)),(PI/2,0,PI),col,.0001)


def claw(u,v,y,h,w,m):
    profile([(u,v),(u+w,v),(u+w+h*.34,v+h),(u+h*.34,v+h)],1,m,0,y)


def stock():
    profile("neck",53,blue,3)
    profile("heel",44,slate,4)
    profile("pad",51,blk,3)
    profile("cheek",63,slate,5)
    panel(913,156,22,109,58,steel,2,c=4)
    for v in (119,192):
        panel(913,v,23,34,65,blue,2,c=4)
    panel(950,135,32,30,4,blue,2,32,5)
    panel(950,135,24,22,4,steel,2,34,4)
    panel(1199,187,53,30,4,blk,1.5,22,7)
    panel(1202,186,34,20,4,blue,2,24,4)
    for i in range(9):
        panel(1158+i*5,214+i*9,25,5,48,blk,.9)
    for u,v,y in [(1073,154,31),(1220,216,22),(914,118,32),(914,192,32)]:
        fastener(u,v,y)
    for i in range(5):
        boss(1099+i*14,169,22,3,2,steel,0)
    if high:
        mark(983,149,31.7,"UH    //    01",11)
        mark(957,194,26.7,"GRAFT",12)
        for j in range(13):
            panel(1240,147+j*12,15,3,52,steel,.4)
    for i in range(3):
        claw(1010+i*13,166,26.7,42,8 if i==0 else 4,gold)


def magazine():
    profile("mag",43,blue,3)
    profile("floor",50,blk,2)
    for s in (-1,1):
        for i in range(3):
            panel(640+i*29,295+i*5,18,85,3,blk,1,21*s,4)
            panel(642+i*29,296+i*5,14,81,3,slate,1,22*s,3)
    profile([(622,321),(718,337),(718,347),(622,331)],49,gold,.75)
    if high:
        for i in range(7):
            panel(630,266+i*7,6,2,1,bright,0,22)
        mark(663,309,24,"50",10)


def furniture():
    profile("lower",45,blue,2.5)
    profile("grip",36,blk,4)
    profile([(819,265),(844,256),(853,260),(904,335),(864,346)],39,blue,3)
    for i in range(10):
        u,v = 829+i*4.6,277+i*7
        profile([(u,v),(u+26,v-11),(u+29,v-7),(u+3,v+4)],40,blk,.4)
    profile([(719,212),(737,218),(731,228),(731,254),(737,260),(800,261),
             (807,253),(811,266),(721,266)],19,steel,1.8)
    profile([(766,219),(782,218),(788,230),(788,243),(781,258),(775,258),
             (781,241),(779,231)],10,steel,1)
    profile([(610,231),(730,250),(730,264),(611,245)],52,slate,2)
    profile([(617,181),(698,181),(712,205),(709,238),(629,225),(629,199)],2,slate,1,22.6)
    mark(639,207,23.9,".50",20)
    mark(639,219,23.9,"BEOWULF",9)
    for u,v in [(620,180),(780,213),(822,179),(748,198)]:
        fastener(u,v,22.6)
    boss(804,194,23,11,6,steel)
    panel(815,194,30,8,6,blk,1,27,3)
    panel(731,199,28,31,7,steel,1,23,4)
    panel(736,199,25,13,6,bright,1,28,3)
    if high:
        for i in range(6):
            panel(727+3*i,199,1,9,1,blk,.2,31)
        mark(790,181,22.8,"01   A",7)


def jacket():
    profile("upper",55,slate,3)
    panel(616,103,567,10,43,steel,1.5)
    tooth = panel(345,96,10,7,42,blue,.7)
    hs.linear_array(tooth, 39, (-14*P,0,0))
    for side in (-1,1):
        panel(634,121,211,21,4,blue,1,28*side,7)
        panel(634,121,206,16,3,dark,.6,30*side,6)
        for i in range(4):
            panel(373+i*43,119,34,11,2,blk,.5,27.7*side,4)
        panel(437,154,166,37,7,blue,2,29*side,6)
        for i in range(6):
            panel(380+i*23,154,17,22,3,blk,1,32*side,4)
        for i in range(3):
            claw(749+i*17,106,27.9*side,59,11 if i==0 else 5,gold if i<2 else bone)
        for u,v in [(378,108),(669,149),(844,151),(875,151),(890,151)]:
            fastener(u,v,28*side,5.5)
    panel(574,151,73,21,6,steel,2,29,8)
    for u in (557,574,591):
        fastener(u,151,32)
    mark(797,127,27.7,"FENRIR",12)
    mark(800,139,27.7,"SCAR-UH",8)
    # Wolf mask and paired fangs on the flat left face.
    for s in (-1,1):
        for outline,col in [([(0,8),(9,7),(21,-4),(18,12),(22,22),(13,21),(8,30),(3,25),(0,27)],bone),
                            ([(2,18),(16,13),(9,20)],blue), ([(1,26),(7,28),(3,38)],gold)]:
            profile([(865+s*u,115+v) for u,v in outline],.7,col,0,28 if col==bone else 28.7)
    for u in (331,344):
        panel(u,145,10,63,65,steel,1.5,c=3)
    if high:
        for u in range(540,735,7):
            panel(u,108,2,3,1,blue,0,27.7)
        mark(621,155,27.7,"F / 01",10)
        for i in range(6):
            panel(386+i*23,155,1,14,1,bright,0,34)
    tube(153,331,155,13,steel)
    for u,r,w,m in [(300,19,19,blue),(265,14,21,blk),(173,16,27,blue),(155,20,14,steel),
                    (144,21,9,bright),(49,21,95,steel),(33,19,17,blue),(32,14,2,dark)]:
        tube(u,u+w,155,r,m,.8)
    for i in range(4):
        panel(65+i*20,155,11,19,42,blk,.6,c=3)
    tube(129,139,155,22,gold,.8)


def slide():
    # Visible from the hip. The black track stays behind as this whole block moves.
    for side in (1,-1):
        panel(585,121,100,15,6,bright,1,32*side,4)
        for i in range(4):
            claw(597+i*8,115,35.3*side,12,4,steel)
    boss(551,121,44,10,22,steel,1)
    panel(548,121,35,24,27,steel,2.5,64,6)
    panel(548,121,26,17,6,blue,1.5,77,4)
    for i in range(3):
        claw(537+i*6,115,80.1,12,3,gold)
    panel(547,121,4,13,19,gold,.4,66).location.z += 12*P
    if high:
        mark(568,125,35.3,"UH",10,blk)


def under():
    panel(471,181,221,14,48,steel,2)
    profile([(325,177),(552,177),(584,193),(577,220),(551,233),(321,233),
             (308,219),(308,194)],52,blue,3)
    panel(435,205,175,44,55,slate,2,c=8)
    for side in (-1,1):
        panel(429,205,137,28,3,steel,1.6,28*side,5)
        for i in range(7):
            claw(368+i*17,195,29.6*side,20,9,blk)
        for u in (342,538):
            fastener(u,207,26.6)
    mark(315,213,26.7,"10",16,gold)
    tube(237,332,205,21,steel)
    tube(243,261,205,24,blue)
    tube(238,245,205,23,gold)
    tube(236,238,205,17,dark,0)
    tube(286,316,205,24,blk)
    panel(269,182,24,24,30,steel,2)
    # Offset wing. The bead is at (u=351, v=95, depth=67) in this projection.
    wing = [(23,133),(27,108),(49,108),(58,101),(65,105),(57,119),(42,127)]
    finish(hs.section("wing",[(y*P,Z(v)) for y,v in wing],X(362),X(340)),blue,1.5)
    finish(hs.cyl_between("post",(X(351),54*P,Z(107)),(X(351),67*P,Z(95)),4*P,16),steel,.45)
    tube(343,360,95,4.4,steel,.4,24,67)
    tube(359,362,95,3.2,ice,.2,24,67)


def sight():
    panel(736,86,119,18,63,steel,2,c=4)
    panel(739,76,99,14,68,blue,2,c=3)
    panel(734,68,88,5,58,blk,1)
    panel(766,67,28,8,27,blue,1.5)
    # Long, thin chamfers keep the sky visible through the arch.
    arch = [(-34,74),(-34,28),(-26,16),(-18,12),(18,12),(26,16),(34,28),
            (34,74),(29,74),(29,30),(23,20),(17,17),(-17,17),(-23,20),(-29,30),(-29,74)]
    def hoop(shape,near,far,m,b):
        finish(hs.section("hood",[(y*P,Z(v)) for y,v in shape],X(far),X(near)),m,b)
    hoop(arch,686,708,blue,1.1)
    for s in (-1,1):
        panel(705,64,35,17,7,steel,1,32*s,4)
        boss(704,64,36*s,8,6,steel,1)
        fastener(704,64,39*s)
        panel(738,79,37,12,3,blk,.6,35*s,4)
        claw(728,74,36.8*s,10,6,gold)
        claw(738,74,36.8*s,10,3,gold)
        panel(782,78,9,14,11,steel,.9,23*s)
        tube(786,788,78,3,bright,.3,12,23*s)
    mark(743,91,31.7,"VX1",8)
    hs.text("rear","F   /   5 0",8*P,(X(796),18*P,Z(89)),(PI/2,0,-PI/2),bone)
    panel(793,85,6,10,14,blk,.5,-20)


def lamp():
    panel(797,85,2,4,10,ice,.4,-20)
    panel(764,78,10,5,2,ice,.3,35)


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
    glass.data.materials.append(blue)
    dot.data.materials.append(ice)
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
        scene.render.filepath = "/tmp/fenrir_"+key+".png"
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
    bake.unwrap(lo,boost={"Blued":1.2,"Storm":1.25,"Void":.45,"Rubber":.8,"Nickel":1.25},
                angle_deg=38,margin=.0016)
    tex = bake.bake_textures(hi,lo,mats,2048,os.path.join(os.path.dirname(OUT),"textures"),
                             "fenrir",cage=.0012,ray=.004,grime=.36)
    bpy.data.objects.remove(hi,do_unlink=True)
    bake.apply_baked_material(lo,tex,"fenrir",emission_strength=2.5)
    meshes = split(lo)
    for mesh in meshes:
        mesh.modifiers.new("export_faces","TRIANGULATE")
    bake.export_gltf_many(meshes,OUT)
