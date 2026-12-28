"""Deadweight. Run finish.py then build.py with Blender 5.2's bpy, SciPy,
Numba, Pillow, OpenCV and a C compiler, as for Deep Water. --draft for quick bakes.
One metre per unit, fore +Y, port -X, deck Z = 0. The rails have a clip
body independent of the steel deck. No raised lip to snag a ragdoll.
"""
import json
import math
from pathlib import Path
import sys

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent/"island")]
import bkit
import ikit
from ikit import rot_x, rot_y, rot_z
from envkit import basis_from_dir
from hardware import (hardware, life_ring, chest, drum, reel, crate, bollard, raft, capstan,
                      DARK, STEEL, GOLD, RED, IVORY, AQUA, BLACK, ICE, HOT)
from bake import DeckBake

OUT = HERE.parents[2]/"assets"/"levels"/"freighter"
COATS = [(.62,.063,.026),(.032,.205,.21),IVORY,(.032,.104,.355),GOLD,DARK]
SIDES = (-1,1)
k = ikit.Kit(OUT/"materials.json",(-20,-40,20,40))
box, cyl = k.box, k.cyl


def beam(a,b,w,d,color=GOLD,mat="paint"):
    v = np.subtract(b,a)
    box((np.array(a)+b)/2,(w,d,np.linalg.norm(v)),mat,color,R=basis_from_dir(v))


def point(p, c, energy, reach=7, dyn=True, radius=.14):
    k.marker("light",p,type="POINT",color=c,energy=energy,radius=radius,range=reach,dyn=dyn)


def flood(p, aim, watts=840, c=ICE):
    v = np.subtract(aim,p)
    v = v/np.linalg.norm(v)
    R = basis_from_dir(v)
    box(p,(1.32,.71,.32),"paint",DARK,R=R)
    for i in [-1,0,1]:
        box(p+R@[i*.407,0,.177],(.37,.58,.05),"lamp",c,R=R,emit=16)
    k.marker("light",p+v*.39,type="SPOT",dir=v.tolist(),spot=87,color=c,
             energy=watts,radius=.28,range=23,dyn=True)


def beacon(p,c=RED):
    x,y,z=p
    cyl(p,(x,y,z+.09),.18,"paint",BLACK,sides=8)
    cyl((x,y,z+.09),(x,y,z+.32),.112,"lamp",c,sides=8,emit=14)
    point((x,y,z+.31),c,13,3,False)


def rail(a,b,coating=IVORY,high=.91,thin=False):
    n = math.ceil(np.linalg.norm(np.subtract(a,b))/2.22)
    for p in np.linspace(a,b,n+1):
        cyl(p,p+[0,0,high],.04,"paint",coating,6)
    for z in ([high*.5,high] if thin else [.28*high,.61*high,high]):
        cyl(np.add(a,(0,0,z)),np.add(b,(0,0,z)),.04 if z==high else .017,
            "paint" if z==high else "inox",coating if z==high else STEEL,6)


def hull():
    # Plate seams, lash sockets, gutters, numbered crane rails.
    k.lm=.35
    box((0,0,-4.9),(32,76,9.74),"paint",DARK,faces=["+x","-x","+y","-y"])
    k.col((0,0,-3.9),(32,76,7.8),"steel_post")
    k.lm=1.42
    for x in range(-16,16,4):
        for y in range(-38,38,4):
            box((x+2,y+2,-.04),(4,4,.08),"deck",faces=["+z"])
    k.lm=.78
    for s in SIDES:
        box((15.98*s,0,-6.52),(.12,76,.45),"paint",RED)
        k.col((s*16.07,0,7),(.2,77,20),"rail",clip=True)
        k.col((0,s*38.07,7),(33,.2,20),"rail",clip=True)
        for y in [-38,38]:
            rail((0,y,0),(s*16,y,0))
        # Long open throwing stations between runs of knocked-down rail.
        for a,b in [(-38,-29),(-23,-17),(-11,-4),(4,11),(17,23),(29,38)]:
            rail((s*15.93,a,0),(s*15.93,b,0),GOLD,.81)
            for y in (a,b):
                box((s*15.93,y,.755),(.114,.12,.085),"lamp",HOT,emit=3)
            life_ring(k).place((s*15.82,(a+b)*.5,.506),rot_z(90))
        for x,w,tint in [(15.64,.18,GOLD),(12.36,.075,IVORY),(11.96,.12,DARK),(11.85,.052,STEEL),(3.33,.092,GOLD)]:
            box((s*x,0,.002),(w,75.9,.004),"paint",tint,faces=["+z"])
        for y in range(-36,38,4):
            box((s*14.94,y,.004),(.087,2.3,.008),"paint",IVORY,faces=["+z"])
            box((s*15.63,y,.008),(.39,.81,.01),"danger",faces=["+z"])
            for x in (3.59,11.58):
                box((s*x,y,.013),(.19,.34,.026),"paint",BLACK)
                box((s*x,y,.026),(.079,.226,.014),"inox")
        for i,y in enumerate((-20,-5,5,20)):
            q = np.array([s*13.48,y,.008])
            R = rot_z(-90*s)
            k.quad(*[q+R@[x,v,0] for x,v in [(-1.2,-.38),(1.2,-.38),(1.2,.38),(-1.2,.38)]],
                   "sign",rect=str(i+2))
    # Locking ring and escape hatch in the centre of the transfer bay.
    for r,w,tint in [(4.41,.14,GOLD),(4.74,.04,IVORY),(1.73,.1,STEEL)]:
        for a in np.arange(0,360,6):
            if 4<r and (a+6)%90 < 12:
                continue
            box(rot_z(a)@[r,0,.009],(w,r*.106,.009),"paint",tint,a,faces=["+z"])
    cyl((0,0,0),(0,0,.039),1.67,"tread",STEEL,32)
    for i in range(12):
        box(rot_z(i*30)@[1.58,0,.05],(.105,.156,.033),"inox",yaw=i*30)
    for y in (-26,26):
        for s in SIDES:
            box((s*5,y,.009),(7,.15,.012),"danger",faces=["+z"])
    k.lm=1


def container(x,y,z,skin,yaw=90,open_ends=False,hung=False):
    """One ISO 20 ft unit, including the insides of accessible boxes.
    Four vertical lock bars, gasket and locking cams on both service ends.
    """
    R=rot_z(yaw)
    def p(a,b,h):
        return np.array((x,y,z))+R@[a,b,h]
    tint=COATS[skin]
    k.lm=.74 if z<3 else .39
    if not open_ends:
        k.col(p(0,0,1.3),(6,2.52,2.6),"sheet_metal",yaw)
    else:
        for side in SIDES:
            k.col(p(0,side*1.21,1.3),(6,.1,2.6),"sheet_metal",yaw)
            box(p(0,side*1.21,1.3),(6,.1,2.6),"paint",STEEL,yaw)
        k.col(p(0,0,2.53),(6,2.52,.14),"sheet_metal",yaw)
        box(p(0,0,.011),(6,2.41,.022),"tread",yaw=yaw)
        for a in [-2,0,2]:
            box(p(a,0,2.39),(.17,1.3,.067),"lamp",HOT,yaw,emit=3)
            point(p(a,0,2.19),HOT,10,4,a==0)
        for a in np.linspace(-2.88,2.88,7):
            for side in SIDES:
                box(p(a,side*1.12,1.18),(.09,.08,2.4),"paint",DARK,yaw)
            box(p(a,0,2.394),(.09,2.25,.084),"paint",DARK,yaw)
        for side in SIDES:
            for h in (.15,1.13,2.1):
                cyl(p(-2.93,side*1.053,h),p(2.93,side*1.053,h),.043,"inox",sides=7)
            k.sign(p(0,side*1.025,1.71),1.23,.31,yaw+(180 if side>0 else 0),"sign","11")
    box(p(0,0,2.555),(5.98,2.5,.09),"paint",tint,yaw)
    if hung:
        box(p(0,0,.07),(6,2.52,.14),"tread",DARK,yaw)
    for s in SIDES:
        k.quad(p(-s*2.97,-s*1.261,.055),p(s*2.97,-s*1.261,.055),p(s*2.97,-s*1.261,2.56),p(-s*2.97,-s*1.261,2.56),
               "side%d"%skin,uv=(.002,.002,.998,.998))
        for h in (.06,2.54):
            box(p(0,s*1.234,h),(5.99,.122,.12),"paint",tint,yaw)
        for v in SIDES:
            box(p(s*2.949,v*1.226,1.3),(.107,.149,2.596),"paint",tint,yaw)
            for h in (.084,2.516):
                box(p(s*2.93,v*1.233,h),(.147,.15,.154),"inox",STEEL,yaw)
        if open_ends:
            box(p(s*2.938,0,2.46),(.124,2.43,.17),"danger",yaw=yaw)
            continue
        k.quad(p(s*2.965,-s*1.231,0),p(s*2.965,s*1.231,0),p(s*2.965,s*1.231,2.599),p(s*2.965,-s*1.231,2.599),
               "doors",np.array(tint)*.65+.136,uv=(.002,.002,.998,.998))
        k.kind="detail"
        for v in [-1.023,-.282,.282,1.023]:
            cyl(p(s*3.002,v,.063),p(s*3.002,v,2.55),.027,"inox",sides=6)
            for h in (.21,1.98):
                box(p(s*3.007,v,h),(.096,.118,.075),"inox",STEEL,yaw)
            box(p(s*3.033,v+(.117 if v<0 else -.117),.794),(.08,.312,.046),"inox",yaw=yaw)
        k.kind="main"
    k.lm=1


def stacks():
    for s in SIDES:
        container(-7.65,s*13,0,3 if s<0 else 4)
        container(-7.65,s*7,0,0 if s<0 else 1)
    # The roof route weaves between the inboard and outboard stacks.
    for j in range(3):
        container(-10.27,-11,j*2.6,[1,0,2][j])
        container(-5.03,12,j*2.6,[0,3,4][j])
        container(10.27,12,j*2.6,[5,4,1][j])
        container(5.03,-12,j*2.6,[2,1,0][j])
    for x,y,a,c in [(-5.03,-5.83,4,1),(-10.27,6.1,2,3),(5.03,8.9,1,0),
                    (10.27,-8.9,3,4),(7.65,11.9,3,2),(7.65,-11.9,4,5)]:
        if x==7.65:
            container(x,y,0,a,open_ends=True)
        else:
            container(x,y,0,a)
        container(x,y,2.6,c)
    # A cross-deck shortcut cuts underneath the spine.
    box((-7.65,0,2.478),(2.56,8.02,.244),"tread",STEEL,col="steel_post")
    for s in SIDES:
        box((-7.65+s*1.27,0,2.44),(.109,8,.286),"danger")
        rail((-7.65+s*1.23,-3.9,2.6),(-7.65+s*1.23,3.9,2.6),GOLD,.81,True)
        box((-7.65,s*2.4,2.307),(1.71,.165,.09),"lamp",HOT,emit=6)
        point((-7.65,s*2.4,2.1),HOT,31,5)
        a,b=(-7.65,s*22.5,0),(-7.65,s*15.94,2.624)
        k.ramp_col(a,b,2.52,"steel_post",.185)
        R=rot_x(-s*math.degrees(math.atan(.4)))
        mid=np.array([-7.65,s*19.25,1.3])
        box(mid-R[:,2]*.09,(2.52,7,.18),"tread",R=R)
        for t in SIDES:
            box(mid+R@[t*1.21,0,.015],(.112,7,.048),"paint",GOLD,R=R)
        for y in np.arange(-3.28,3.3,.46):
            box(mid+R@[0,y,.009],(2.26,.056,.022),"inox",DARK,R=R)
    # Offset end blocks leave gaps through to each rail.
    container(7.05,-20.37,0,0,-12)
    container(6.41,20.34,0,4,14)
    container(-5.52,26.74,0,3,-9)
    container(-5.52,26.74,2.6,0,-9)
    container(7.67,30.7,0,2)
    container(-3.67,-29.02,0,1,0)
    container(-3.67,-29.02,2.6,5,0)


def crane():
    # Twin box girders, diagonal braces, trolley, lifting frame and slings.
    k.lm=.44
    for s in SIDES:
        x=s*11.94
        box((x,0,.48),(1.11,5.22,.96),"danger",col="steel_post")
        for t in SIDES:
            a,b=(x,t*2.15,.91),(x,t*1.17,11.8)
            beam(a,b,.95,.77)
            k.col((x,t*1.66,6.35),(.95,.77,11),"steel_post",rx=t*5.14)
            beam((x,t*1.22,8.66),(x-s*3.57,t*1.22,11.85),.59,.51)
            for z in [1.46,2,2.54]:
                box((x,t*(2.15-(z-1)*.09),z),(.984,.847,.274),"paint",BLACK)
        box((x,0,10.88),(1,3.44,.42),"paint",GOLD)
        box((x,0,12.84),(2.4,4.46,.38),"paint",DARK)
        beacon((x,0,13.04))
        for n in range(28):
            cyl((x+s*.54,-.26,1+n*.37),(x+s*.54,.26,1+n*.37),.025,"inox",sides=5)
        for t in SIDES:
            cyl((x+s*.54,t*.26,1),(x+s*.54,t*.26,11.27),.041,"paint",GOLD,6)
        box((0,s*1.17,12.14),(29,1,1.24),"paint",GOLD)
        box((0,s*1.17,11.5),(29,1.13,.13),"paint",DARK)
        box((0,s*1.17,12.8),(29,1.14,.142),"paint",IVORY)
        rail((-14.38,s*1.62,12.84),(14.38,s*1.62,12.84),GOLD,1,True)
        k.sign((-4.3,s*1.68,12.14),5.27,.79,180 if s>0 else 0,"sign","1")
        for i in range(-7,8):
            if -7 <= 2*i <= -1.6:
                continue
            box((2*i,s*1.682,12.14),(.075,.079,1.16),"paint",GOLD)
        for t in SIDES:
            flood((t*8.03,s*1.87,11.26),(t*4,s*6,0),1060)
            flood((t*11.91,s*2.5,6.88),(t*13,s*10,0),490,HOT if t<0 else ICE)
            beam((t*11.94,s*1.51,7.1),(t*11.91,s*2.5,7.1),.16,.16)
    # Cable loops in the festoon track, hoist motor and cabin glazing.
    for y in (-1.49,1.49):
        for j in range(9):
            start=-11.42+j*1.2
            k.tube([(start+1.2*t,y,11.51-(.85+.25*math.sin(j*1.4))*math.sin(t*math.pi))
                    for t in np.linspace(0,1,9)],.032,"rubber",sides=5)
    for x in (-1.34,5.83):
        box((x,0,13.28),(.45,3.14,.76),"danger")
        beacon((x,0,13.72))
    box((2.41,0,13.43),(5.7,3.4,1.2),"paint",GOLD)
    box((.59,-1.02,14.6),(1.54,1.32,1.63),"paint",IVORY)
    box((.59,-1.02,14.84),(1.59,1.37,.86),"lamp",HOT,emit=.78)
    box((.59,-1.02,15.45),(1.76,1.5,.15),"paint",DARK)
    for x in (-.05,.56,1.25):
        box((x,-1.73,14.84),(.087,.137,1.04),"paint",DARK)
    k.lm=1
    container(2.41,0,5.69,0,0,hung=True)
    for t in SIDES:
        box((2.41,t*.94,8.5),(5.91,.37,.41),"danger")
        for s in SIDES:
            for u in (-.09,.09):
                cyl((2.41+s*2.74,t*.94+u,8.5),(2.41+s*2.11,t*.59+u,13),.043,"rubber",sides=6)
            box((2.41+s*2.74,t*.94,8.62),(.41,.48,.48),"paint",GOLD)
            box((2.41+s*2.74,t*1.19,8.6),(.21,.092,.16),"lamp",RED,emit=13)
    for x in (.3,4.53):
        box((x,0,5.66),(.161,1.92,.067),"lamp",ICE,emit=8)
        point((x,0,5.44),ICE,151,9)


def bridge():
    # Sheltered afterdeck under the wheelhouse, open to port and starboard.
    box((0,-34.95,2.93),(20,5.34,.39),"paint",IVORY,col="steel_post")
    box((0,-36.93,1.39),(20,1.24,2.78),"paint",STEEL,col="steel_post")
    for x in [-9.62,-5,0,5,9.62]:
        box((x,-32.62,1.37),(.56,.65,2.74),"paint",IVORY,col="steel_post")
        box((x,-32.62,.47),(.58,.67,.94),"danger")
        box((x,-32.25,2.14),(.36,.12,.2),"lamp",RED,emit=6)
        point((x,-32.02,2.14),RED,28,5,False)
    for x in [-7.24,-2.4,2.4,7.24]:
        box((x,-34.12,2.65),(2.1,.25,.11),"lamp",HOT,emit=5)
        point((x,-34.12,2.42),HOT,59,6)
        box((x,-36.26,1.12),(1.37,.16,2.24),"paint",IVORY,chamfer=.071)
        cyl((x,-36.13,1.54),(x,-36.18,1.54),.26,"inox")
        cyl((x,-36.11,1.54),(x,-36.13,1.54),.202,"paint",BLACK)
        k.sign((x,-36.15,.74),.71,.19,180,"sign","14")
    k.lm=.46
    for i in range(3):
        z=3.1+i*2.85
        w=16-i*2 if i<2 else 21
        box((0,-35,z+1.36),(w,4.53,2.72),"paint",IVORY,col="steel_post")
        box((0,-35,z+2.79),(w+1.63,5.87,.24),"paint",STEEL,col="steel_post")
        rail((-w/2-.73,-32.23,z+2.9),(w/2+.73,-32.23,z+2.9),IVORY,1,True)
        for x in np.arange(-w*.5+.78,w*.5-.25,1.45):
            bright = int(x*2+4)%5 in (0,1,3)
            box((x,-32.7,z+1.48),(1.33,.225,1.27),"paint",DARK)
            box((x,-32.57,z+1.48),(1.11,.061,.99),"lamp",HOT if bright else (.27,.51,.72),emit=.82 if bright else .094)
            for t in SIDES:
                box((x+t*.328,-32.53,z+1.48),(.035,.09,1.14),"paint",DARK)
            box((x,-32.51,z+1.65),(1.21,.064,.043),"paint",DARK)
            box((x,-32.47,z+2.18),(1.4,.59,.091),"paint",STEEL)
        for s in SIDES:
            for y in (-36.35,-34.96,-33.57):
                box((s*(w/2+.035),y,z+1.48),(.17,1.24,1.18),"paint",DARK)
                box((s*(w/2+.14),y,z+1.48),(.09,.99,1),"lamp",HOT,emit=1.23)
            if i==2:
                beacon((s*10.41,-32.35,z+2.9),RED if s<0 else (.02,1,.44))
    k.sign((0,-32.06,6.45),6.6,.85,180,"sign","0",emit=.21)
    for s in SIDES:
        for x,y in [(s*7,-32.5),(s*9.3,-32.49)]:
            cyl((x,y,3.11),(x,y,8.64),.119,"paint",RED)
        flood((s*6.79,-31.9,8.31),(s*5,-22,0),1290)
        flood((s*10.17,-31.9,8.31),(s*13,-25,0),617)
        cyl((s*4,-35,11.69),(s*4,-35,15.7),.23,"paint",IVORY)
        k.lathe((s*4,-35,15.24),[(.7,0),(.81,.21),(.81,.76),(.69,1.19),(.41,1.47),(.12,1.6)],"paint",IVORY)
    mast(-35,11.66)
    k.lm=1


def mast(y,z):
    cyl((0,y,z),(0,y,z+10.13),.33,"paint",IVORY,r1=.109)
    for i,w in enumerate((7.28,4.8,3.1)):
        h=z+4.2+i*1.82
        box((0,y,h),(w,.34,.27),"paint",IVORY)
        for s in SIDES:
            beam((0,y,h-1.5),(s*w*.49,y,h),.12,.12,IVORY)
            cyl((s*w*.45,y,h),(s*w*.45,y,h+1.32),.044,"inox",sides=6)
    beacon((0,y,z+10.13))
    for s in SIDES:
        cyl((0,y,z+7.7),(s*6.3,y,z),.027,"rubber",sides=5)


def forecastle():
    # The chip consignment. A customs inspection table, isolated power,
    # two separate stands for the live shipment. Targets go on at runtime.
    box((0,34.2,.88),(4.78,3.31,1.76),"paint",STEEL,col="sheet_metal")
    box((0,34.2,1.78),(4.83,3.39,.12),"danger")
    mast(34.2,1.84)
    for s in SIDES:
        flood((s*3.32,33.96,5.99),(s*3,25,0),818)
        beam((s*6.3,34.2,0),(s*6.3,34.2,1.94),.34,.34,IVORY)
        hardware(k,capstan,s*6.3,34.2)
        k.col((s*6.3,34.2,1.66),(.37,.37,.6),"steel_post")
        k.sign((s*1.11,32.52,1),1.59,.48,0,"sign","6")
        beacon((s*2.22,32.79,1.85))
        x,y=2.54*s,28.9
        box((x,y,.48),(2.11,1.44,.96),"tread",DARK,col="sheet_metal")
        box((x,y,.935),(2.19,1.53,.117),"danger")
        k.sign((x,y-.733,.56),1.64,.41,0,"sign","12")
        k.marker("chips",(x,y,1.))
        box((x,y-.75,.174),(1.8,.04,.055),"lamp",(.06,.94,1),emit=6)
        point((x,y-.915,.32),(.13,.91,1),12,3,False)
        hardware(k,reel,11.2*s,31.12,90)
        hardware(k,bollard,s*14.95,35.36)
    for x in [-11.69,11.69]:
        for y in [-17.32,17.32]:
            cyl((x,y,0),(x,y,8.23),.092,"paint",STEEL)
            k.col((x,y,4.08),(.2,.2,8.16),"steel_post")
            cyl((x,y,8.13),(x*.53,y,8.13),.085,"paint",IVORY)
            beam((x,y,6.19),(x*.71,y,8.13),.104,.104,IVORY)
            beacon((x,y,8.18))
            flood((x*.54,y,7.96),(x*.11,y*.78,0),793,ICE if y<0 else (1,.78,.49))
            flood((x,y,7.96),(x*1.21,y*.59,0),433)
            cyl((x,y,.31),(x,y,1.79),.16,"danger")


def cover():
    # Hydraulic hoses run along the hatch seals into the two winches.
    for s in SIDES:
        for t in (0,.14):
            k.tube([(s*(11.56+.27*math.sin(a*1.52)+t),a,.049) for a in np.arange(-15.2,16,.45)],
                   .039,"rubber",sides=6)
        for y in (-25.4,25.4):
            for j in range(6):
                a=abs(y)-1.46+j*.48
                box((s*3.36,math.copysign(a,y),.016),(.59,.211,.013),"paint",GOLD,34*s,faces=["+z"])
    for x,y,h,w,d,a in [
        (-1.55,-20.97,1.25,2.4,1.4,-10),(1.97,-13.38,1.55,1.91,1.46,0),
        (-1.59,-7.75,1.09,2.5,1.41,5),(6.7,-4.08,1.36,2.45,1.73,-13),
        (-4.71,3.62,1.32,1.71,1.26,16),(3.48,3.67,1.04,2.67,1.42,-9),
        (-1.18,12.43,1.61,2.14,1.32,0),(1.11,18.78,1.03,1.92,1.44,-16),
        (-11.13,24.8,1.6,2.38,1.51,-7),(-12.57,-24.73,1.14,1.45,1.37,-13),
        (11.31,-28.13,1.56,2.62,1.36,14),(10.29,26.61,1.09,2.08,1.52,-7)]:
        crate(k,x,y,a,h,w,d)
    for x,y,a,c in [(-8.62,-26,0,RED),(-3.34,-13.1,-40,AQUA),(1.6,-5,17,RED),
                     (4.9,.5,90,GOLD),(-2.92,7,-29,RED),(6.56,5.27,-18,AQUA),
                     (3,14.85,0,RED),(-4.38,19.74,21,GOLD),(-1.63,23.68,-12,AQUA),
                     (7.71,24.39,0,DARK),(-8.77,31.1,15,RED),(4.13,-28.24,0,AQUA)]:
        hardware(k,chest,x,y,a,c)
    for x,y,a in [(-5.68,-18.38,90),(8.51,-25.26,26),(-3.92,-1.08,73),
                  (1.49,8.2,-17),(-4.08,24.59,-10),(10.12,17.22,90)]:
        hardware(k,reel,x,y,a)
    for x,y in [(-1.22,-16.1),(2.36,-21.9),(7.35,-16.92),(12.66,-4.84),
                (-9.87,-16.9),(-5.05,7),(5.33,16.97),(-10.28,18.6),(4.16,24.15)]:
        for i,(u,v) in enumerate([(-.342,0),(.342,0),(0,.59)]):
            hardware(k,drum,x+u,y+v,color=RED if i else AQUA)
    for s in SIDES:
        for y in (-31.2,-12.66,12.66,30.4):
            hardware(k,bollard,s*15.04,y)
        for y in (-20,20):
            hardware(k,raft,s*14.86,y,90)
        hardware(k,capstan,s*11.83,-34.42)
        hardware(k,drum,-7.65-s*.925,6.94*s,0,RED,z=2.6)
    # Reinforced, interrupted arc of portable heavy covers around the hatch.
    for a in (21,119,217,298):
        x,y,_=rot_z(a)@[3.55,0,0]
        R=rot_z(a+90)
        for h,w,d,f in [(.09,2.23,.6,.18),(.56,2.09,.35,.81),(.99,2.16,.42,.109)]:
            box((x,y,h),(w,d,f),"danger" if h>.9 else "tread",R=R)
        k.col((x,y,.52),(2.18,.47,1.04),"steel_post",a+90)


def markers():
    k.marker("player_start",(2.03,-26.08,.06),yaw=7.)
    for x,y,z in [
        (-8,34,0),(9.96,35,0),(0,36.54,0),(10.47,29.3,0),(-6,30.68,0),
        (-9,23.7,0),(6.7,22.65,0),(7.65,12,0),(13.17,11,0),(-13.22,7.1,0),
        (-7.65,10,2.6),(0,15.61,0),(-7.65,1,0),(9.12,1.21,0),
        (-13.56,-8,0),(7.65,-11.64,0),(-7.65,-10,2.6),(-5.22,-9.93,0),
        (-12.96,-18.96,0),(5.76,-18.22,0),(13.56,-22.89,0),
        (-9.48,-29.97,0),(-7,-34.5,0),(0,-34.3,0),(8.7,-34.75,0),(13.43,-36,0)]:
        k.marker("spawn",(x,y,z+.08))
    for y in [-24,0,24]:
        k.marker("probe",(0,y,3.5),s=[32,26,10])
        for s in SIDES:
            k.marker("audio",(s*16,y,-2),sound="surf",volume=-5)
            k.marker("audio",(s*12,y,4),sound="rigging",volume=-9)
    for name,p in [("generator",(0,-33.2,1)),("pump",(-10,1,2)),("exhaust",(10,14,1)),("hum",(0,30,.74))]:
        k.marker("audio",p,sound=name,volume=-7)
    for name,eye,target in [
        ("gantry",(-2,-17,1.64),(2,1,4.23)),("bridge",(2.13,-16.3,1.62),(0,-35,4.61)),
        ("transfer",(-7.82,-2.32,4.17),(3,2,2)),("port",(-13.99,-15.67,1.7),(-15,7,1.67)),
        ("manifest",(.16,23.82,1.68),(1.4,31.4,1.47)),("bow",(7.21,36.91,1.71),(10.3,60,-2)),
        ("lee",(15.61,3,1.64),(24,8,-5)),("reefer",(7.61,-14.3,1.55),(7.73,-7.51,1.24)),
        ("aerial",(32,-50,38),(0,0,1.5)),("plan",(0,-.02,67),(0,0,0))]:
        k.marker("camera",eye,name=name,target=target)


if __name__ == "__main__":
    bkit.new_scene()
    for part in (hull, stacks, crane, bridge, forecastle, cover, markers):
        part()
        print(part.__name__,k.stats(),flush=True)
    soup = ikit.Soup(k,np.zeros((129,129)))
    soup.clear.fill(1.)
    size = 3072
    print("Texels per m",soup.unwrap(size),flush=True)
    layout = dict(colliders=k.colliders,markers=k.markers,water_z=-7.15,play=[-16,-38,16,38])
    (OUT/"layout.json").write_text(json.dumps(layout,separators=(",",":")))
    print(ikit.export(soup,str(OUT/"freighter")),flush=True)
    DeckBake(soup,k).write(OUT/"lightmap.png",size,2 if "--draft" in sys.argv else 10)
