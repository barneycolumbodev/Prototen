"""Blender hardware for the working deck. Upright +Z, looking forward +Y."""
import numpy as np
import bkit as b
from ikit import rot_y, rot_z

DARK = (.064,.095,.118)
STEEL = (.28,.36,.39)
IVORY = (.85,.83,.73)
RED = (.88,.073,.028)
GOLD = (.99,.41,.032)
AQUA = (.025,.295,.31)
BLACK = (.028,.037,.048)
ICE = (.71,.87,1.)
HOT = (1.,.39,.088)


@b.model
def drum(k):
    m = b.Model(k)
    prof = [(.29,0),(.31,.015),(.31,.032),(.296,.05)]
    for h in (.285,.61):
        prof += [(.296,h-.024),(.313,h-.012),(.313,h+.015),(.296,h+.023)]
    prof += [(.296,.86),(.311,.87),(.311,.91),(.288,.911),(.28,.89)]
    m.add(b.lathe(prof), "paint", group=1)
    m.add(b.lathe([(.297,.36),(.297,.54)],caps=False),"paint",IVORY)
    m.add(b.lathe([(.048,.89),(.05,.918),(.036,.923)],n=6),"inox",at=(.16,.1,0))
    return m.done(floor=True)


@b.model
def capstan(k):
    m = b.Model(k)
    m.add(b.box((1.58,1.58,.18),.035,1),"paint",DARK,at=(0,0,.09))
    m.add(b.lathe([(.68,.16),(.68,.26),(.6,.31),(.59,.53),(.52,.63),(.46,.65)]),"paint",AQUA)
    m.add(b.lathe([(.61,.65),(.61,.73),(.39,.81),(.36,1.17),(.52,1.28),(.56,1.38),(.5,1.43)]),"inox",STEEL)
    for h in (.85,.927,1.004,1.081):
        m.add(b.lathe([(.37,h-.044),(.435,h-.02),(.435,h+.022),(.37,h+.044)],caps=False),"wood",(.31,.32,.33))
    for angle in range(0,360,45):
        p = rot_z(angle) @ [.68,.68,.17]
        m.add(b.lathe([(.053,0),(.055,.07)],n=6),"inox",at=p)
    m.add(b.lathe([(.32,1.43),(.3,1.485)]),"paint",GOLD)
    return m.done(floor=True)


@b.model
def reel(k):
    m = b.Model(k)
    for s in (-1,1):
        m.add(b.box((.23,1.28,.18),.02,1),"paint",GOLD,at=(s*.77,0,.09))
        m.add(b.prism([(-.55,.14),(.55,.14),(.17,.93),(-.17,.93)],-.07,.07,.018,1),
              "paint",GOLD,at=(s*.77,0,0),R=rot_z(90)@b.rot_x(90))
        m.add(b.lathe([(.69,-.035),(.73,-.02),(.73,.018),(.68,.04)]),"paint",RED,at=(s*.6,0,.79),R=rot_y(90))
        m.add(b.lathe([(.16,-.05),(.16,.05),(.126,.08)],n=8),"inox",at=(s*.86,0,.79),R=rot_y(s*90))
    prof = []
    for x in np.linspace(-.518,.518,15):
        prof.extend([(.509,x-.036),(.551,x-.017),(.551,x+.017)])
    m.add(b.lathe(prof,n=13),"rubber",(.43,.52,.57),at=(0,0,.79),R=rot_y(90))
    return m.done(floor=True)


@b.model
def chest(k):
    m = b.Model(k)
    m.add(b.box((1.62,1.12,.86),.065,2),"paint",group=1,at=(0,0,.46))
    m.add(b.box((1.65,1.15,.175),.031,1),"paint",STEEL,at=(0,0,.935))
    for s in (-1,1):
        for x in (-.69,-.51,.51,.69):
            m.add(b.box((.089,.045,.846),.014,1),"paint",group=1,at=(x,s*.566,.445))
        for x in (-.33,.33):
            m.add(b.box((.099,.067,.236),.012,1),"inox",at=(x,s*.572,.808))
        m.add(b.box((.47,.028,.216),.005,1),"rubber",at=(0,s*.566,.63))
        m.add(b.box((.372,.063,.045),.01,1),"inox",at=(0,s*.604,.651))
        m.add(b.box((.13,1.13,.104),.01,1),"paint",BLACK,at=(s*.71,0,.055))
    return m.done(floor=True)


@b.model
def raft(k):
    m = b.Model(k)
    m.add(b.lathe([(.14,-.97),(.36,-.91),(.45,-.78),(.45,.78),(.36,.91),(.14,.97)]),
          "paint",IVORY,at=(0,0,.64),R=rot_y(90))
    for s in (-1,1):
        m.add(b.lathe([(.455,-.055),(.455,.055)],caps=False),"paint",RED,at=(s*.49,0,.64),R=rot_y(90))
        m.add(b.box((.13,.94,.44),.025,1),"paint",STEEL,at=(s*.49,0,.22))
    return m.done(floor=True)


@b.model
def life_ring(k):
    m = b.Model(k)
    for i in range(8):
        pts = [(np.cos(a)*.374,0,np.sin(a)*.374) for a in np.linspace(i*np.pi/4,(i+1)*np.pi/4,5)]
        m.add(b.tube(pts,.089,sides=7,caps=False),"paint",IVORY if i%2 else RED)
    return m.done()


@b.model
def bollard(k):
    m = b.Model(k)
    m.add(b.box((.66,1.45,.14),.024,1),"paint",STEEL,at=(0,0,.07))
    for s in (-1,1):
        m.add(b.lathe([(.24,.13),(.205,.2),(.205,.69),(.26,.73),(.26,.8),(.218,.825)]),"paint",GOLD,at=(0,s*.36,0))
    return m.done(floor=True)


def hardware(k, kind, x, y, yaw=0, color=RED, z=0):
    """The working envelope, including the rig, doubles as cover."""
    dims = {capstan:(1.42,1.42,1.48),reel:(1.74,1.37,1.48),chest:(1.64,1.16,1.02),
            raft:(1.94,.9,1.09),bollard:(.64,1.4,.82),drum:(.62,.62,.91)}
    size = dims[kind]
    kind(k).place((x,y,z),rot_z(yaw),tints={1:color})
    k.col((x,y,z+size[2]/2),size,"steel_post" if kind in (capstan,reel,bollard) else "sheet_metal",yaw,
          shape="cyl" if kind in (drum,capstan) else "box")
    if kind == chest:
        for s in (-1,1):
            p = (x,y,z) + rot_z(yaw) @ (.03,s*.568,.29)
            k.sign(p,.46,.136,yaw+(180 if s>0 else 0),"sign","13")


def crate(k, x, y, yaw=0, h=1.32, w=2.3, d=1.3, z=0):
    R = rot_z(yaw)
    def pt(a,b,c):
        return np.array([x,y,z])+R@[a,b,c]
    k.bevel(pt(0,0,h/2),(w,d,h),"wood",yaw=yaw,surface="crate")
    for s in (-1,1):
        for v in (.11,h-.11):
            k.box(pt(0,s*d*.5,v),(w,.072,.16),"wood",(.63,.62,.58),yaw)
            k.box(pt(s*w*.5,0,v),(.072,d,.16),"wood",(.67,.61,.52),yaw)
        for a in (-w*.38,w*.38):
            k.box(pt(a,s*(d/2+.044),h/2),(.063,.014,h),"inox",DARK,yaw)
        k.box(pt(s*w*.38,0,h+.005),(.063,d+.1,.018),"inox",DARK,yaw)
        k.sign(pt(0,s*(d/2+.005),h*.55),.71,.18,yaw+(180 if s>0 else 0),"sign",str([7,10,11,13][int(abs(x*8))%4]))
        for side in (-1,1):
            k.box(pt(side*(w*.5-.09),s*(d/2+.024),h*.5),(.15,.081,h),"wood",(.59,.54,.47),yaw)
            for u in (.085,h-.085):
                k.cyl(pt(side*(w*.5-.09),s*(d/2+.064),u),pt(side*(w*.5-.09),s*(d/2+.075),u),.026,"inox",sides=6)
