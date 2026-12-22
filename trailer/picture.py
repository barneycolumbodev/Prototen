"""Conform Godot AVI plates. The only drawn elements are typography, light and editorial FX."""
import argparse, re, math, subprocess as sp
from functools import lru_cache
import cv2 as cv
import numpy as np
from PIL import Image,ImageFont,ImageDraw
from timeline import *
cv.setNumThreads(2)
cv.ocl.setUseOpenCL(False)
W,H=1280,720
S=(W,H)
BLK=(12,10,9)
RED=(30,48,239)
WHITE=(224,239,241)
X=np.arange(W,dtype=np.float32)[None,:]
Y=np.arange(H,dtype=np.float32)[:,None]
V=((X-639.5)/640)**2+((Y-359.5)/360)**2
vignette=np.clip(1-.105*V**1.4,.72,1)
vignette=cv.merge([vignette]*3)
grains=np.random.default_rng(441)
dust=grains.normal(0.,1.,(H,W)).astype(np.float32)
paper=grains.normal(0.,8.,(H,W)).astype(np.float32)
fuzz=cv.resize(grains.normal(0,1,(50,88)).astype(np.float32),S,interpolation=cv.INTER_CUBIC)
grainloop=[cv.merge([grains.normal(0,1.5,(H,W)).astype(np.int16)]*3) for i in range(8)]
def smooth(a,b,t):
    u=min(1,max(0,(t-a)/(b-a)))
    return u*u*(3-2*u)
def lerp(a,b,u):return a+(b-a)*u
def warp(img,k=1,x=0,y=0,angle=0,wrap=True,center=(640,360)):
    if k==1 and x==y==angle==0:return img.copy()
    m=cv.getRotationMatrix2D(center,angle,k)
    m[:,2]+=[x,y]
    return cv.warpAffine(img,m,S,flags=cv.INTER_LINEAR,borderMode=cv.BORDER_REFLECT_101 if wrap else cv.BORDER_CONSTANT)
def solid(color):
    p=np.empty((H,W,3),np.uint8); p[:]=color;return p
def maskmix(a,b,m):
    if m.dtype!=np.float32: m=m.astype(np.float32)*(1/255)
    if m.ndim==2: m=cv.merge([m]*3)
    return cv.add(cv.multiply(a,m,dtype=cv.CV_8U),cv.multiply(b,1.-m,dtype=cv.CV_8U))
def blend(a,b,q): return cv.addWeighted(a,1-q,b,q,0.)
def tint(a,bg,fg):
    if a.ndim==3: a=cv.cvtColor(a,cv.COLOR_BGR2GRAY)
    table=np.stack([np.linspace(x,y,256,dtype=np.uint8) for x,y in zip(bg,fg)],axis=-1)
    return cv.LUT(cv.cvtColor(a,cv.COLOR_GRAY2BGR),table.reshape(1,256,3))
def split(pic,dx=4):
    b,g,r=cv.split(pic)
    return cv.merge([np.roll(b,-dx,1),g,np.roll(r,dx,1)])
def radial(pic,mag,center=(640,360)):
    acc=pic
    for i in range(1,6):
        acc=blend(acc,warp(pic,1+mag*i/5,center=center),1/(i+1))
    return acc
def glitch(pic,f,strength):
    rng=np.random.default_rng(234+f)
    out=split(pic,max(1,round(8*strength)))
    for j in range(11):
        y=rng.integers(0,H-1)
        k=rng.integers(1,24)
        out[y:y+k]=np.roll(out[y:y+k],int(rng.normal(0,56*strength)),1)
    return out
def markmask():
    # The linear contours are those of the actual main menu mark.
    svg=(HERE / 'graft.svg').read_text()
    img=np.zeros((640,3200),np.uint8)
    for d in re.findall(r'<path d="([^"]+)"',svg):
        rings=[]
        for seq in re.findall('M([^Z]+)Z',d):
            k=re.findall(r'[HLV]|[0-9]+',seq)
            x,y=int(k[0]),int(k[1])
            v=[(x,y)]; i=2
            while i<len(k):
                op=k[i];i+=1
                if op=='H':x=int(k[i]);i+=1
                if op=='V':y=int(k[i]);i+=1
                if op=='L':x,y=int(k[i]),int(k[i+1]);i+=2
                v.append((x,y))
            rings.append(np.int32([[round(8*(x+6-y*math.tan(math.radians(4)))),8*y] for x,y in v]))
        cv.fillPoly(img,rings,255,cv.LINE_AA)
    return img
logo=markmask()
def mark(width):
    w=int(round(width)); h=round(w*.2)
    if w>1700:
        k=w/3200
        return cv.warpAffine(logo,np.float32([[k,0,640-w*.5],[0,k,360-h*.5]]),S,flags=cv.INTER_LINEAR)
    out=np.zeros((H,W),np.uint8)
    x=(1280-w)//2;y=(720-h)//2
    crop=cv.resize(logo,(w,h),interpolation=cv.INTER_AREA)
    out[y:y+h,max(0,x):min(1280,x+w)]=crop[:,max(-x,0):min(w,1280-x)]
    return out
def lettering(text,size,path,track=0):
    f=ImageFont.truetype(path,size)
    a=Image.new('L',(round(f.getlength(text)+track*len(text)+size),round(size*1.55)))
    d=ImageDraw.Draw(a)
    x=size*.36
    for ch in text:
        d.text((x,size*1.15),ch,font=f,fill=255,anchor='ls')
        x+=f.getlength(ch)+track
    return np.array(a.crop(a.getbbox()))
nimbus='/usr/share/fonts/opentype/urw-base35/NimbusSansNarrow-Bold.otf'
mono='/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf'
def hunter_text():
    out=np.zeros((H,W),np.uint8)
    for i,word in enumerate(['HUNTER','KILLER']):
        m=lettering(word,365,nimbus,-9)
        m=cv.resize(m,(571,160),interpolation=cv.INTER_AREA)
        y=207+i*175
        out[y:y+160,71:642]=m
    logo_id=lettering('HK-09',58,mono,7)
    out[149:185,72:243]=cv.resize(logo_id,(171,36),interpolation=cv.INTER_AREA)
    for j in range(5): cv.rectangle(out,(269+j*16,151),(277+j*16,184),255,-1)
    cv.line(out,(71,576),(642,576),255,3,cv.LINE_AA)
    cv.line(out,(347,183),(642,183),255,2,cv.LINE_AA)
    return cv.warpAffine(out,np.float32([[1,-.083,31],[0,1,0]]),S)
type_hk=hunter_text()
line_y=Y-360+(X-640)*.085
def streak(pic,k,y=0):
    if k<.005:return pic
    glow=(np.exp(-np.abs(line_y-y)/10)*.64+np.exp(-np.abs(line_y-y)/2)*1.5)*k
    return cv.add(pic,np.clip(glow[:,:,None]*np.array([71,107,255],np.float32),0,255).astype('uint8'))
def embers(pic,f,amount=1):
    p=pic.copy()
    r=np.random.default_rng(498)
    for i in range(205):
        startx,starty=r.random(2)*[W,H];v,k,lum=r.random(3)
        x=int((startx+(1+v*5)*f)%1280)
        y=int((starty-(.5+v*2)*f+6*np.sin(f*.073+i))%720)
        d=round(1+v*v*5)
        col=tuple(int(q*lum*amount) for q in [47,90+65*k,245])
        cv.line(p,(x,y),(x+d,y-int(d*.45)),col,1,cv.LINE_AA)
    return p
def endcard(f):
    i=f-byname['title'].start
    t=i/(byname['title'].stop-byname['title'].start)
    w=934.+i*.47+100*math.exp(-i*.37)
    m=mark(w)
    hot=math.exp(-i*.085)
    off=round(172*math.exp(-i*.22)+2)
    m=np.where(line_y<0,np.roll(m,off,axis=1),np.roll(m,-off,axis=1))
    m[np.abs(line_y)<(1.55+hot*4.2)]=0
    # Ink loss in the logo and oblique highlights along the freshly cut edges.
    wear=np.clip(paper*1.28-1.+fuzz*2.6,-40,6)
    wear[np.abs(paper)>27]=-131
    bg=solid(BLK)
    d=(np.exp(-V*1.73)*(.55+.4*hot)+np.exp(-np.abs(line_y)/78.)*.3)
    grey=np.uint8(np.clip((d*87+fuzz*4.8+dust*4.),0,255))
    bg=cv.add(bg,tint(grey,(0,0,0),(12,10,82)))
    bg=embers(bg,i,.85)
    ink=solid(WHITE)
    ink=cv.add(ink,cv.merge([wear]*3),dtype=cv.CV_8U)
    if i<3: bg,ink=solid(RED),solid(BLK)
    if i>=3 and i<8: ink=blend(ink,solid(RED),.4)
    p=maskmix(ink,bg,m)
    if 3<=i<8: p=glitch(p,f,.84-i*.074)
    if i>2:
        p=streak(p,1.85*hot)
        if i in (19,20):p=split(p,3)
    if 6<=i<32:
        k=i-6
        x=(X-(-20+58*k+.5*(Y-360)))/47
        glow=39*np.exp(-x*x)*(m/255)
        p=cv.add(p,cv.merge([glow]*3),dtype=cv.CV_8U)
    return blend(p,solid((0,0,0)),smooth(.84,.991,t))
def warning(pic,f,u):
    i=f-byname['warning'].start
    a=1.44+.12*u
    plate=warp(pic,a,188-34*u,48+17*u,3.,False)
    g=cv.cvtColor(plate,cv.COLOR_BGR2GRAY).astype(np.float32)
    mat=np.clip((g-16)*2.5+(np.sin(X*1.12)*np.sin(Y*1.01))*21+paper*.93,0,255).astype('uint8')
    duotone=tint(mat,(13,9,7),(199,219,233))
    blue,green,red=cv.split(plate)
    eye=(red>165)&(red>1.55*green)&(X>704)
    duotone[eye]=(22,43,250)
    grime=np.uint8(np.clip(231+fuzz*6.7+paper+np.sin(Y*1.8)*2,0,255))
    back=tint(grime,(17,12,77),(31,46,247))
    # Contrasting poster fields are cut on the same diagonal as the GRAFT mark.
    x0=712-38*u-(Y-360)*.132
    p=maskmix(duotone,back,np.clip(X-x0+.45,0.,1.).astype('float32'))
    p[(X-x0>7)&(X-x0<11)]=RED
    top=warp(type_hk,1.+.025*u,-240*(1-smooth(0,4,i))-26*u,0,0,False)
    p=maskmix(solid((12,10,9)),p,top)
    if i<3:p=glitch(p,f,(3-i)*.42)
    if i>=37:p=glitch(p,f,(i-36)*.25)
    return p
@lru_cache(None)
def table(style):
    k=np.array([0,8,22,42,72,107,154,200,230,255])
    if style=='robot':
        levels=[[13,9,7],[19,14,10],[38,30,23],[66,53,43],[100,85,69],[140,125,109],[182,169,163],[211,206,206],[225,233,242],[241,248,255]]
    elif style=='hotel':
        levels=[[11,9,7],[19,15,12],[33,26,22],[53,47,42],[78,74,71],[110,109,104],[156,152,149],[193,194,192],[215,221,221],[239,244,249]]
    else:
        levels=[[13,9,8],[21,16,13],[37,30,27],[60,51,47],[90,82,78],[127,119,115],[171,163,160],[205,205,209],[226,230,238],[242,248,253]]
    return np.uint8(np.stack([np.interp(np.arange(256),k,z) for z in np.transpose(levels)],axis=1)).reshape(1,256,3)
def grade(a,c):
    robot=c.name in ('march','distance','brace','vents','ignition','rail','saw')
    style='robot' if robot else ('hotel' if c.name in ('hostage','hound','shock') else 'street')
    p=cv.LUT(a,table(style))
    y=cv.cvtColor(p,cv.COLOR_BGR2GRAY)
    # Local contrast in armour and the midtones, independent of lightmap level.
    lift=.2 if robot else .095
    if c.name in ('bank','belt','throw','gauss','wire','kick','scope','run'):lift=.18
    small=cv.resize(y,(160,90),interpolation=cv.INTER_AREA)
    detail=cv.subtract(y,cv.resize(cv.GaussianBlur(small,(0,0),2.5),S),dtype=cv.CV_16S)
    grey=cv.addWeighted(y,.92,detail,lift,0,dtype=cv.CV_8U)
    p=cv.addWeighted(p,.80 if robot else .9,cv.cvtColor(grey,cv.COLOR_GRAY2BGR),.23 if robot else .13,0.)
    curve=cv.addWeighted(y,1.,detail,lift,0,dtype=cv.CV_8U)
    d=cv.subtract(curve,y,dtype=cv.CV_16S)
    p=cv.add(p,cv.merge([d]*3),dtype=cv.CV_8U)
    v=cv.multiply(p,vignette,dtype=cv.CV_8U)
    glow=cv.threshold(cv.resize(p,(256,144),interpolation=cv.INTER_AREA),158,255,cv.THRESH_TOZERO)[1]
    glow=cv.resize(cv.GaussianBlur(glow,(0,0),3.8),S)
    v=cv.addWeighted(v,1.,glow,.057,0.)
    if c.name in ('bank','throw','scope','lash','glass','spray','bolt','reflex','swing','double','belt','wire','kick','teak','run'):
        v=cv.LUT(v,np.uint8(255*(np.arange(256)/255)**.911))
    return v
# Specific mechanical impulses for impact, shutter, and flash. No shake on the sustained POV moves.
EVENTS={'drop':[30],'bank':[42,53,59,69],'hostage':[71],'throw':[63],'coil':[55,74],
    'rupture':[25,70],'rail':[16],'shock':[18],'magnum':[56],'kick':[23,40,78],
    'double':[68,75],'finish':[46,59,71,94],'saw':[10,18,37,54,68,77]}
TRANS={'drop':'flash','run':'speed','pack':'speed','bank':'speed','hostage':'speed','teak':'flash',
 'throw':'speed','coil':'speed','rupture':'flash','belt':'speed','march':'flicker','rail':'flicker',
 'saw':'speed','shock':'red','slide':'red','magnum':'red','wire':'red',
 'kick':'speed','double':'speed','master':'flash','finish':'speed'}
def grind(pic,source):
    # Short trails from the contact point of the shielded wrist and the wheel.
    sparks=np.zeros_like(pic)
    emission=0.
    for t in [10,18,37,54,68,77]:
        age=source-t
        if not 0<=age<8:continue
        rng=np.random.default_rng(809+t)
        x0,y0=536,574
        emission=max(emission,math.exp(-age*.88))
        for j in range(39):
            v=rng.uniform(16.,92.)
            a=rng.normal(.32,.58)
            vx,vy=-v*math.cos(a),-v*math.sin(a)
            life=rng.uniform(2.25,8.)
            d=age+rng.random()*.53
            if d>=life: continue
            def pt(q):return (round(x0+vx*q),round(y0+vy*q+q*q*2.35))
            glow=math.sqrt(1.-d/life)
            col=tuple(float(x*glow) for x in [rng.uniform(69,148),rng.uniform(152,234),255])
            cv.line(sparks,pt(max(d-rng.uniform(.11,.62),0)),pt(d),col,1 if j%5 else 2,cv.LINE_AA)
    if not sparks.any():return pic
    p=cv.add(pic,sparks)
    p=cv.addWeighted(p,1.,cv.GaussianBlur(sparks,(13,13),3.),1.18,0.)
    g=np.exp(-((X-536)**2+(Y-574)**2)/4400)*emission
    return cv.add(p,cv.merge([g*54,g*133,g*236]),dtype=cv.CV_8U)

# Motions use source frames so that they follow editorial speed ramps.
WIRE=round(byname["wire"].time(40)*FPS)
EVENTS.update({'lash':[30,69],'reflex':[20],'glass':[20,29],'spray':[20],
               'swing':[64],'heavy':[11,28],'link':[79],'breach':[47],'cannon':[47],'counter':[52,58],
               'plunge':[71],'hostage':[72]})
TRANS.update({'reflex':'flicker','swing':'speed','lash':'speed','heavy':'speed',
              'salvo':'flicker','plunge':'speed'})
@lru_cache(None)
def badge(name):
    abbr,text,color={'rx':('RX-9','REFLEX OVERCLOCK',(244,213,87)),
                    'rk':('RK-8','REQUISITION KEY   /   MK III',(62,182,255)),
                    'scar':('SCAR-UH','FENRIR',(75,130,246))}[name]
    short=lettering(abbr,48,nimbus,.35)
    word=lettering(text,17,mono,1.4)
    w=max(short.shape[1]+22,word.shape[1]+24)
    box=np.zeros((75,w+4,3),np.uint8)
    m=np.zeros_like(box[:,:,0])
    for l,x,y,col in [(short,16,5,WHITE),(word,17,52,color)]:
        box[y:y+l.shape[0],x:x+l.shape[1]]=col
        m[y:y+l.shape[0],x:x+l.shape[1]]=l
    m[4:67,0:6]=255; box[4:67,0:6]=color
    return box,m
def locator(img,key,i):
    stamp,m=badge(key)
    total={'rx':57,'rk':44,'scar':50}[key]
    if i<0 or i>total:return img
    reveal=smooth(0,7,i)
    alpha=(1-smooth(total-7,total,i))*smooth(0,3,i)
    h,w=m.shape
    x=round(61-10*(1-reveal));y=565
    q=img[y-21:y+h+13,:x+w+45]
    v=np.arange(q.shape[1])/q.shape[1]
    t=np.arange(q.shape[0])/q.shape[0]
    shadow=np.clip((1.-v**2)[None,:]*np.minimum(1,np.minimum(t,1.-t)*6)[:,None]*.75*alpha,0,1)
    q[:]=np.uint8(q*(1-shadow[:,:,None]))
    r=img[y:y+h,x:x+w]
    a=(m/255.*alpha)[:,:,None]
    a[:,int(w*reveal):]=0
    r[:]=np.uint8(stamp*a+r*(1-a))
    return img
def muzzle(pic,src):
    # Use the motion of the muzzle and the actual shots recorded on set.
    for shot,x,y in [(39,545,332),(50,243,359),(72,1099,338),(93,1151,350),(114,1208,365)]:
        d=src-shot
        if -.45<=d<5:
            gain=np.exp(-max(0,d)*.77)
            s=-1 if shot<70 else 1
            xf=x+26*s
            lum=(np.exp(-(((X-xf)/118)**2+((Y-y)/80)**2))*.66+
                 np.exp(-abs(X-xf)/215.-abs(Y-y)/4.)*.48+
                 np.exp(-(((X-xf)/46)**2+((Y-y)/25)**2))*.84)*gain
            pic=cv.add(pic,cv.merge([lum*90,lum*183,lum*247]),dtype=cv.CV_8U)
    return pic

def embellish(pic,c,f,source):
    n=c.name
    i=f-c.start
    u=i/(c.stop-c.start)
    left=c.stop-1-f
    if n=='title': return endcard(f)
    if n=='warning': return warning(pic,f,u)
    p=grade(pic,c)
    k=1+(c.push-1)*smooth(0,.76,u)
    dx=dy=degr=0.
    if n=='opening':return p
    if n=='drop':
        dy=5*smooth(22,31,source)
        k=1.018
    if n=='counter':
        k=1.+.085*smooth(42,60,source)
        p=cv.LUT(p,np.uint8(255*(np.arange(256)/255)**.902))
    if n=='march':
        k=1.045+.035*math.sin(u*math.pi)
        dy=(k-1)*317
        if i<6:p=blend(solid((3,4,5)),p,smooth(0,6,i))
    if n=='pack':
        dy=-8.*smooth(.1,1.,u)
    if n=='saw':
        # The camera gives ground as the motor pushes, then reacts with each trigger press.
        k=1.045+.115*smooth(.1,.61,u)-.065*smooth(.63,.85,u)+.17*smooth(.86,1.,u)
        dx=3.2*math.sin(f*1.67)+11.*math.sin(7.3*u)
        dy=2.4*math.sin(f*1.1)-4*math.cos(7.*u)+60*(k-1)
        degr=.15*math.cos(i*.91)+1.3*math.sin(8.*u-.8)
        p=grind(p,source)
    if n=='glass':
        k=1.38+.12*u
        dx=-114+114*u
        dy=89-87*smooth(.28,.94,u)
    if n=='spray':
        k=1.21+.067*u
        dx=48*u
        dy=69-56*smooth(.48,1.,u)
    if n=='lash':
        k=1.+.09*smooth(36,54,source)+.34*smooth(59,72,source)-.28*smooth(87,108,source)
        dy=53*smooth(57,74,source)-46*smooth(88,108,source)
        if abs(source-69)<1.:p=split(p,3)
    if n=='bolt':
        if i<6:p=radial(p,.09*(1-i/6)**2)
        p=muzzle(p,source)
    if n=='link':
        k=1+.22*(1-smooth(77,86,source))+.11*smooth(85,101,source)*(1-smooth(103,111,source))
    if n=='swarm':
        p=cv.LUT(p,np.uint8(255*(np.arange(256)/255)**.90))
        if i<2:p=blend(split(p,3-i),solid((250,250,239)),.49 if i==0 else .12)
    if n in ('plunge','salvo','strike','breach','signal'):
        p=cv.LUT(p,np.uint8(255*(np.arange(256)/255)**.86))
    if n in ('breach','strike','cannon'):
        if n=='cannon':
            p=cv.LUT(p,np.uint8(255*(np.arange(256)/255)**.91))
        # Track the cyan heat trail in the actual plates. Catch its bloom on the optics.
        if 47<=source<67:
            b,g,r=cv.split(p)
            hot=cv.min(cv.subtract(b,r),cv.subtract(g,r))
            mask=cv.min(cv.subtract(hot,12),cv.subtract(g,133))
            mask[0:97]=0
            mask[584:]=0
            glow=cv.GaussianBlur(mask,(15,15),4.5)
            halo=cv.resize(cv.GaussianBlur(cv.resize(mask,(256,144)),(19,19),5.1),S)
            pulse=cv.addWeighted(glow,1.41,halo,2.12,0.).astype(np.float32)
            p=cv.add(p,cv.merge([pulse,pulse*.86,pulse*.4]),dtype=cv.CV_8U)
        if n=='breach':
            z=smooth(29,46,source)-smooth(59,76,source)
            k+=.142*z
            dx=8*z
            dy=5*z
        if n=='strike':
            k=1.093-.093*smooth(59,76,source)
        if n=='cannon':
            k+=.045*smooth(28,47,source)
    if n=='plunge' and 55<source<70:
        p=blend(p,radial(p,.046),.52*math.sin((source-55)*math.pi/15))
    if n=='ignition':
        k=1.+.072*smooth(.24,.89,u)
        flare=smooth(.18,.49,u)*(1.-smooth(.58,.93,u))
        if flare>.01:
            # Small horizontal camera flare driven by the red scanner.
            blue,green,red=cv.split(p)
            match=cv.inRange(p,(0,45,196),(128,157,255))
            match[:,:505]=0; match[:,844:]=0; match[475:,:]=0; match[:125,:]=0
            area,_,sizes,centers=cv.connectedComponentsWithStats(match)
            if area>1:
                ix=1+np.argmax(sizes[1:,4]); x,y=centers[ix]
                if sizes[ix,4]>130:
                    g=np.float32((np.exp(-abs(X-x)/175.-abs(Y-y)/4.)+np.exp(-((X-x)**2+(Y-y)**2)/4100))*flare)
                    p=cv.add(p,cv.merge([g*14,g*28,g*95]),dtype=cv.CV_8U)
    if n=='wire':
        # Hit the manually steered cross on the consonant. Maintain the arc through the cut.
        k=1.+.23*smooth(0,.58,u)+.39*smooth(34,43,source)-.43*smooth(44,61,source)
        dx=-43*smooth(39.,47.,source)+32*smooth(48.,60.,source)
        dy=42*smooth(37,47,source)
    if n=='kick':
        k=1.+.16*smooth(26.,39.,source)-.16*smooth(43.,54.,source)
    if n=='master':
        if source>=85:k=1.4+.24*(source-85)/17
    if n=='finish':k=1.+.17*smooth(.47,1.,u)
    if n=='hound':k=1.05+.18*smooth(0,.64,u)
    if n=='throw':k=1.05+.19*smooth(.4,.72,u)
    if n=='coil':k=1.+.15*smooth(.37,.61,u)
    if n=='belt':k=1.18+.11*u
    if n=='scope':k=1.+.16*smooth(.14,.65,u)
    impact=0
    if n in EVENTS:
        for b in EVENTS[n]:
            delta=f-round(c.time(b)*FPS)
            if 0<=delta<6: impact=max(impact,(1-delta/6.)**2)
    if impact:
        k+=.039*impact
        dx+=impact*math.sin(f*4)*6
        dy+=impact*math.cos(f*3)*6
        p=cv.addWeighted(p,1+impact*.062,p,0,impact*7)
    p=warp(p,k,dx,dy,degr)
    if n=='wire' and WIRE<=f<(WIRE+7):
        power=((WIRE+7)-f)/7
        p=streak(p,power*.68,2)
        if f==WIRE:p=split(p,4)
    if n=='double' and abs(source-68)<1.:p=split(p,2)
    if n in ('drop','kick','finish','shock','rail','hostage','coil','rupture') and impact>.38:
        p=split(p,round(2*impact))
    if n=='finish' and left<4:
        p=blend(p,tint(p,(5,6,13),RED),.2*(4-left))
    if i<5:
        style=TRANS.get(n)
        if style=='speed':p=radial(p,.072*(1-i/5)**2)
        if style=='dark':p=blend(solid((4,4,4)),p,smooth(0,5,i))
        if style=='flash' and i<3:p=blend(p,solid((209,232,255)),.34*(1-i/3)**2)
        if style=='flicker' and i<3:p=glitch(p,f,(3-i)*.30)
        if style=='red' and i<4:
            if n=='drop':p=radial(p,.07*(1-i/4))
            elif i<2:
                p=blend(p,tint(p,(12,9,9),RED),.83-i*.39)
                p=glitch(p,f,.78-i*.26)
    if n in ('shock','slide','magnum','wire') and i<35:
        if i in (13,14):p=split(p,4)
        if i in (0,1,2):p=streak(p,.68-.21*i,-28)
    if n in ('reflex','glass'):p=locator(p,'rx',f-byname['reflex'].start-2)
    if n=='link':p=locator(p,'rk',i-3)
    if n in ('heavy','bolt'):p=locator(p,'scar',f-byname['heavy'].start-1)
    return p
flow=cv.DISOpticalFlow_create(cv.DISOPTICAL_FLOW_PRESET_FAST)
flow.setFinestScale(1)
def shutter(last,cur,w):
    if w<.09:return last
    if w>.91:return cur
    def thumb(p):
        return cv.cvtColor(cv.resize(p,(640,360),interpolation=cv.INTER_AREA),cv.COLOR_BGR2GRAY)
    a,b=thumb(last),thumb(cur)
    if cv.mean(cv.absdiff(a,b))[0]>26:
        return last if w<.5 else cur
    def sample(pic,a,b,t):
        warp=cv.resize(flow.calc(a,b,None),S)
        x,y=cv.split(warp)
        return cv.remap(pic,X-x*(2*t),Y-y*(2*t),cv.INTER_LINEAR,borderMode=cv.BORDER_REPLICATE)
    return blend(sample(last,a,b,w),sample(cur,b,a,1-w),smooth(.29,.71,w))
def render(c,only=None):
    if c.src:
        cap=cv.VideoCapture(str(TAKES / (c.src+'.avi')))
        assert cap.isOpened(),c.name
        index=-1
        last=None
    for f in range(c.start,c.stop):
        if only!=None and f not in only:continue
        src=c.frame(f)
        q=math.floor(src)
        if c.src:
            while index<q+1:
                index+=1
                if index==0 or index>=q:
                    last=None if index==0 else cur
                    ok,cur=cap.read()
                    if not ok:
                        raise RuntimeError(f'Cannot decode {c.src} at frame {index}')
                else: cap.grab()
            assert last is not None, (c.name,q,index)
            # Interpolate the deliberate slow moves. Keep gunfire and impacts on native frames.
            if c.name in ('drop','opening','distance','brace','ignition','march','warning','saw','wire','kick','bank','rupture','finish','link','heavy','lash','bolt','swarm','cannon') and (src-q>.08 and src-q<.92):
                img=shutter(last,cur,src-q)
            else:
                img=last if src-q<.5 else cur
        else:img=None
        p=embellish(img,c,f,src)
        if f<LENGTH-5:p=cv.add(p,grainloop[f%8],dtype=cv.CV_8U)
        yield f,p
    if c.src:cap.release()
def test():
    stills = BUILD / 'stills'
    stills.mkdir(exist_ok=True)
    for c in cuts:
        selected={round(c.start+u*(c.stop-c.start-1)) for u in [.21,.51,.82]}
        if c.name=='wire':selected|={WIRE,(WIRE+9)}
        if c.name=='opening':selected|={11,20}
        for f,img in render(c,selected):
            cv.imwrite(str(stills / f'{f:04d}.jpg'),img,[cv.IMWRITE_JPEG_QUALITY,95])
def master(remix):
    audio = BUILD / "master.wav" if remix else REFERENCE
    if not audio.is_file():
        raise SystemExit(f"Missing audio source {audio}")
    audio_args = ["-c:a", "copy"]
    if remix:
        audio_args = ["-af", "volume=-1.7dB", "-c:a", "aac", "-b:a", "256k", "-ar", str(SR)]
    dest = BUILD / "GRAFT.mp4"
    temp = dest.with_suffix(".partial.mp4")
    cmd = [
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "rawvideo",
        "-pix_fmt", "bgr24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-i", str(audio),
        "-map", "0:v:0", "-map", "1:a:0",
        "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p",
        "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
        "-c:v", "libx264", "-crf", "15", "-threads", "3", "-preset", "fast", "-g", "60",
        *audio_args, "-metadata", "title=GRAFT — Gameplay Trailer", "-movflags", "+faststart", str(temp)
    ]
    frames = 0
    with sp.Popen(cmd, stdin=sp.PIPE) as out:
        for c in cuts:
            print(c.name, frames, flush=True)
            for f, img in render(c):
                assert frames == f
                out.stdin.write(img.tobytes())
                frames += 1
    if out.returncode or frames != LENGTH:
        raise SystemExit(f"Encode failed after {frames} frames")
    temp.replace(dest)
    print(dest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stills", action="store_true", help="save review images instead of encoding")
    parser.add_argument("--remix", action="store_true", help="use the master.wav made by sound.py")
    args = parser.parse_args()
    check_sources()
    if args.stills:
        test()
    else:
        master(args.remix)
