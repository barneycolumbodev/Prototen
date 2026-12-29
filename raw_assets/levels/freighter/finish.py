"""Deadweight. Generate the shipyard paint, stencils, sheet profiles and sky.
Run with Python, Pillow, NumPy and SciPy. Use the game's Barlow and Noto CJK.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFont, ImageDraw
from scipy.ndimage import map_coordinates, gaussian_filter

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "assets/levels/freighter"
OUT.mkdir(exist_ok=True, parents=True)
FACE = str(ROOT / "assets/ui/type/BarlowSemiCondensed-Bold.ttf")
CJK = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
R = np.random.default_rng(732)
S = 1024
Y, X = np.mgrid[:S, :S] / S
layers = {}
sheets = [Image.new("RGB", (n * 4, n * 4)) for n in (S, S//2, S//2)]


def noise(x, y, nx, ny=None):
    ny = ny or nx
    return map_coordinates(R.normal(size=(ny, nx)), (y * ny, x * nx), mode="grid-wrap", order=3)


def field(n, m=None):
    return noise(X, Y, n, m)


def sat(v):
    return np.clip(v, 0, 1)


def rgb(v):
    return np.repeat(v[..., None], 3, axis=-1)


def paint(color):
    return np.broadcast_to(color, (S, S, 3)).astype(float).copy()


def text(img, box, message, fill="#f3efda", cn=False, slant=False):
    x, y, w, h = box
    f = ImageFont.truetype(CJK if cn else FACE, 180, index=2 if cn else 0)
    a, b, c, d = f.getbbox(message)
    stamp = Image.new("L", (c-a+4, d-b+4))
    ImageDraw.Draw(stamp).text((2-a, 2-b), message, fill=255, font=f)
    stamp = stamp.resize((w, h), Image.Resampling.LANCZOS)
    if slant:
        stamp = stamp.transform((w+h//5, h), Image.Transform.AFFINE, (1, .2, -.2*h, 0, 1, 0))
    img.paste(fill, (x, y), stamp)


def make(name, a, tile=2, height=0., ao=1., rough=.5, metal=.12, patina=.62, stains=False, rects=None):
    # oxide blooms, bleached runnels and linear scuffs, all seamless
    a = np.asarray(a, float)
    i = len(layers)
    fine = R.normal(size=X.shape)
    scale = field(6)*.42 + field(23)*.36 + field(75)*.34 + field(245)*.39 + fine*.36
    salt = field(160, 9)*.42 + field(38, 4)*.37 if stains else field(26)*.22
    rust = sat((scale + salt + .23*field(480) - 1.29) * 3) * patina
    wear = sat(field(17, 470)*.45 + field(62)*.55 + fine*.5 - 1.6)
    a *= rgb(1 + patina*(.118*scale - .19*salt + .08*fine))
    a = a*(1-rgb(rust)) + rgb(rust)*[117, 54, 28] + rgb(wear*patina*102)
    a = np.clip(a, 0, 255)
    gy, gx = np.gradient(gaussian_filter(height + patina*(.25*scale + .12*fine - rust*.44), 1.05))
    nm = np.stack([-gx, gy, np.ones_like(X)], -1)
    nm /= np.linalg.norm(nm, axis=-1, keepdims=True)
    orm = np.stack([sat(ao + .09*scale - .3*rust), sat(rough + .15*rust + .05*scale), sat(metal + .028*fine)], -1)
    for sheet, pixels in zip(sheets, (a, 127.5*(nm+1), orm*255)):
        n = sheet.width//4
        sheet.paste(Image.fromarray(pixels.astype("uint8")).resize((n,n), Image.Resampling.LANCZOS), (i%4*n, i//4*n))
    layers[name] = dict(index=i, tile_m=tile, mean_linear=np.round(((a/255)**2.2).mean((0,1)), 4).tolist(), rects=rects or {})


def panels():
    # Welds and a pair of stamped anti-slip diamonds.
    seam = np.minimum(abs(X-.5), np.minimum(Y, 1-Y))
    rib = np.exp(-((seam*220)**2))
    dim = np.maximum(0, 1-np.abs(np.sin(2*np.pi*(X+Y)*19))*4 - np.abs(np.sin(2*np.pi*(X-Y)*19))*.94)
    make("paint", paint((181,185,183)), 2.9, rough=.45, patina=.9, stains=True)
    make("deck", paint((94,115,116))*rgb(1-.43*np.exp(-seam*115)+.09*field(13)),
         4.5, rib*1.9 + field(180)*.3, 1-rib*.35, .62, .26, 1.05)
    make("tread", paint((151,160,164))*rgb(1+dim*.42), 1.5, dim*10, .8+dim*.2, .46, .52)
    stripe = ((X+Y) * 4 % 1) < .51
    make("danger", np.where(stripe[...,None], [253,167,22], [24,32,34]), 1.6, patina=1)
    make("lamp", paint((255,255,255)), patina=0)
    make("inox", paint((133,140,143))*rgb(1+.095*field(9,492)), rough=.32, metal=.77)
    grain = field(5,290)+field(3,112)+.65*field(60,470)
    make("wood", paint((159,119,81))*rgb(.96+grain*.07), 1.2, grain*.3, rough=.74, metal=0)
    make("rubber", paint((51,54,54)), .8, field(130)*.6, rough=.81, metal=0)


def containers():
    for i, (ink, name, cn) in enumerate([
        ("#ab3821","HAI LONG","海龍航運"), ("#125564","NAN YU","南宇海運"),
        ("#ccc9b6","KOWLOON","九龍冷鏈"), ("#16427a","PACIFIC","太平洋"),
        ("#ce7721","SUN WAH","新華物流"), ("#323e41","HKT","香港貨運")]):
        light = "#112836" if i in (2,4) else "#eee5cb"
        im = Image.new("RGB", (S,S), ink)
        d = ImageDraw.Draw(im)
        if i%2 == 0:
            for j in range(3):
                y = 354+j*89
                d.polygon([(115,y),(216,y),(186,y+62),(85,y+62)], fill=light)
            text(im,(246,365,605,214),name,light,slant=True)
            text(im,(648,618,213,114),cn,light,True)
        else:
            text(im,(193,313,611,229),name,light)
            d.line((192,568,804,568),fill=light,width=14)
            text(im,(326,608,340,146),cn,light,True)
        text(im,(48,73,129,31),"HLCU  3756%d4   8"%i,light)
        text(im,(52,121,51,28),"22G1",light)
        for j in [32,923]:
            d.rectangle((j,16,j+61,29),fill="#f6c52a")
            d.rectangle((j,980,j+61,994),fill="#f6c52a")
        # Long wall UV is one sheet between the corner posts.
        a = np.array(im, float)
        phase = (X*20)%1
        ridge = sat((.31-abs(phase-.5))*9)
        edge = gaussian_filter(np.abs(np.gradient(ridge,axis=1)), 2)
        a *= rgb(.77+.23*ridge-.65*edge-.35*np.exp(-Y*15)-.44*np.exp((Y-1)*12))
        make("side%d"%i, a, height=ridge*5, ao=.68+.32*ridge, rough=.54, stains=True, patina=1)
    im = Image.new("RGB", (S,S), "#babcb9")
    d = ImageDraw.Draw(im)
    for x in (16,527):
        d.rectangle((x,20,x+480,1004),outline="#272e36",width=14)
        for y in range(55,980,157):
            d.rounded_rectangle((x+26,y,x+453,y+99),10,fill="#9fa3a4",outline="#6a7174",width=6)
            d.line((x+29,y+100,x+450,y+100),fill="#e3e2d2",width=5)
    text(im,(578,86,385,51),"SGZU  592033   0","#232a30")
    text(im,(733,177,123,48),"22G1","#1a2430")
    for j, t in enumerate(["MAX GROSS   30 480 KG","TARE                 2 150 KG","NET                 28 330 KG","CU.CAP         33.2 CU.M"]):
        text(im,(683,317+j*49,205,27),t,"#161e28")
    d.rectangle((194,764,366,899),fill="#2d3336")
    for j in range(13):
        d.line((207,773+j*9,350-j*4,773+j*9),fill="#999991",width=3)
    d.polygon([(200,230),(301,331),(200,432),(99,331)],fill="#ee8d11",outline="#141412",width=9)
    text(im,(171,286,58,80),"!","#111a22")
    make("doors",im,height=np.array(im.convert("L"))*.025,patina=1.,stains=True)
    im = Image.new("RGB",(S,S),"#132632")
    d = ImageDraw.Draw(im)
    rects={}
    for i,t in enumerate(["HAI   LONG    /    海龍","NO.  09    •    SWL   40 T","02","04","06","08","E S D     //     7 1","CAUTION   •   HIGH VOLTAGE","AFT    >>>","BOW    >>>","DANGER","KEEP CLEAR","CHIP   /   HK-7","HLCU   97230   3","02    /    機艙","A  -  09"]):
        x,y=i%2*512,i//2*128
        rects[str(i)]=[(x+5)/S,(y+4)/S,(x+507)/S,(y+124)/S]
        ink="#f8f0dd"
        if i in (2,3,4,5,11):
            d.rectangle((x,y,x+511,y+127),fill="#e7ebd7")
            ink="#1b313c"
        if i in (7,10): d.rectangle((x,y,x+511,y+127),fill="#bc3113")
        w=169 if i in (2,3,4,5) else 439
        text(im,(x+(512-w)//2,y+20,w,88),t,ink,i in (0,14))
    make("sign",im,rects=rects,patina=.44)


def sky():
    # Two altitudes of storm cloud on a dome. A ragged break on the beam
    # backlights the lowest layer. Distance haze towards the horizon.
    el, az = np.mgrid[-.5:.5:1024j,0:2:2048j]*np.pi
    z = np.maximum(0,-np.sin(el))
    a = np.cos(el) / (z+.21)
    x,y = np.cos(az)*a, np.sin(az)*a
    def cloud(x,y):
        return sum(noise(x*.07,y*.07,22*2**i)*.58**i for i in range(7))
    p = cloud(x*.81,y*.76)
    q = cloud(x+p*.065+6,y*.84+p*.14)
    light = np.exp(-((np.cos(az)-.79)**2 + (np.sin(az)+.59)**2)*2.1 - (z-.225)**2*12)
    base = rgb(1-z*.64)*[79,97,116] + rgb(light)*[103,108,107]
    veil = sat(.34 + .3*q + .38*p + z*.55)
    cloud_light = rgb(.52 + sat(.44-.29*p)*.45)*[42,54,68]
    base = base*rgb(1-veil) + cloud_light*rgb(veil)
    h = np.exp(-z*12)
    base = rgb(1-h)*base + rgb(h)*[92,109,126]
    base[el>0] *= np.exp(-el[el>0,None]*3)
    Image.fromarray(np.clip(base,0,255).astype("uint8")).save(OUT/"squall.webp",quality=96)


if __name__ == "__main__":
    panels()
    containers()
    for sheet,key in zip(sheets,("albedo","normal","orm")):
        sheet.save(OUT/("ship_"+key+".webp"),quality=95)
    (OUT/"materials.json").write_text(json.dumps(dict(layers=layers),indent=1))
    sky()
