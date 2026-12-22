"""One beat grid drives the editorial cuts, ramps and stereo mix."""
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
BUILD = HERE / 'build'
TAKES = BUILD / 'takes'
REFERENCE = HERE / 'GRAFT-Gameplay-Trailer-v4.mp4'

FPS=30
SR=48000
B=60/132
def beat(b): return .368+b*B
def F(b): return round(beat(b)*FPS)
LENGTH=F(183)
class Take:
    def __init__(self,name,src,cues,push=1.,mix=-15):
        self.name=name
        self.src=src
        self.f=[F(b) if b is not None else 0 for b,i in cues]
        self.i=[i for b,i in cues]
        self.start,self.stop=self.f[0],self.f[-1]
        self.push=push
        self.mix=mix
    def frame(self,f): return float(np.interp(f,self.f,self.i))
    def time(self,i): return float(np.interp(i,self.i,self.f))/FPS
cuts=[
 Take('opening','skyline',[(None,1),(2,39),(4,67)],mix=-21),
 Take('run','rush',[(4,3),(6,27),(8.5,61),(10,84)],1.045,-11),
 Take('reflex','reflex',[(10,0),(11.5,20),(12,27)],1.12,-12),
 Take('glass','wall',[(12,20),(13,35),(14.75,58)],1.,-13),
 Take('swing','reflex',[(14.75,46),(16,64),(16.75,74)],1.06,-13),
 Take('spray','spray-2',[(16.75,16),(17,20),(19,48),(20,63)],1.06,-14),
 Take('pack','dog',[(20,23),(22.25,54)],1.04,-15),
 Take('hound','hounds',[(22.25,2),(24,25),(25,37),(27,62),(27.5,70)],1.13,-12),
 Take('bank','shield-02',[(27.5,2),(30,40),(31,53),(31.5,59),(32.25,69),(34,91)],1.,-14),
 Take('hostage','clinch-2',[(34,4),(35,19),(37,46),(37.5,52),(39,72),(40.5,93)],1.03,-12),
 Take('teak','jungle',[(40.5,37),(42,59),(44,87)],1.07,-12),
 Take('burn','flame',[(44,6),(45,18),(47,46)],1.,-16),
 Take('throw','claw',[(47,12),(48,27),(50,58),(50.5,63),(52,85)],1.15,-13),
 Take('lash','combo-25',[(52,6),(53.5,27),(55,48),(56,59),(57,69),(59,96),(60,111)],1.,-12),
 Take('coil','gauss',[(60,4),(64,55),(65.5,74),(66,82)],1.07,-12),
 Take('scope','air-3',[(66,1),(67.5,19),(68,23)],1.13,-13),
 Take('rupture','spin-2',[(68,17),(68.5,25),(72,70),(72.5,80)],1.,-14),
 Take('drop','landing-2',[(72.5,7),(74,30),(74.75,40)],1.,-13),
 Take('counter','landing-2',[(74.75,40),(75.5,52),(76.5,66)],1.,-12),
 Take('belt','mg',[(76.5,7),(80,50)],1.14,-12),
 Take('heavy','scar-8',[(80,0),(81,11),(82,25),(83,38)],1.04,-12),
 Take('bolt','scar-8',[(83,38),(84,50),(85.5,72),(87.25,93),(89,114),(90,122)],1.,-14),
 Take('march','hk',[(90,1),(94,49)],1.02,-14),
 Take('warning','optic',[(94,48),(97,73)],mix=-25),
 Take('rail','rail-2',[(97,3),(98,16),(100,40)],1.,-14),
 Take('distance','ambush',[(100,1),(107,81)],1.,-20),
 Take('brace','ambush',[(107,82),(110,121)],1.,-18),
 Take('vents','ambush',[(110,122),(113.25,166)],1.,-19),
 Take('ignition','ambush',[(113.25,167),(116,199)],1.,-15),
 Take('saw','takeover',[(116,10),(121.5,77)],1.,-12),
 Take('link','takeover',[(121.5,77),(122.5,89),(123.5,101),(124.25,112),(125,120)],1.,-11),
 Take('swarm','takeover-3',[(125,122),(125.35,124),(126,129),(126.5,135)],1.,-15),
 Take('signal','takeover',[(126.5,133),(127,141)],1.,-14),
 Take('breach','breach-5',[(127,5),(129.5,40),(130,47),(130.75,57),(132,76)],1.,-10),
 Take('cannon','breach-8',[(132,24),(134,47),(134.75,57)],1.,-11),
 Take('strike','breach-6',[(134.75,57),(135,60),(136,76)],1.,-10),
 Take('salvo','salvo',[(136,4),(138.25,38),(139,48),(140,63)],1.,-10),
 Take('plunge','plunge-4',[(140,32),(141.5,52),(143,71),(144,86)],1.,-11),
 Take('shock','arc',[(144,3),(145,18),(146,31)],1.02,-13),
 Take('slide','speed',[(146,19),(148,49)],1.,-13),
 Take('magnum','red',[(148,38),(149.5,56),(150,64)],1.10,-12),
 Take('wire','wire',[(150,3),(152,27),(153,36),(154,40),(155,49),(156,63)],1.,-17),
 Take('kick','kick',[(156,2),(157.5,23),(159,40),(160,52),(161.5,78),(162,87)],1.,-12),
 Take('double','sweep-12',[(162,10),(164,41),(166,68),(166.5,75),(167,83)],1.,-13),
 Take('master','boss',[(167,54),(169,83),(170,102)],1.085,-14),
 Take('finish','punch',[(170,26),(171.5,46),(172.5,59),(173.5,71),(175,94),(175.5,104)],1.,-14),
 Take('title',None,[(175.5,0),(183,100)],mix=-100)
]
assert all(c.stop==d.start for c,d in zip(cuts,cuts[1:]))
byname={c.name:c for c in cuts}
def check_take(name, path):
    """Reject a partial recording before it can replace a usable take."""
    import cv2 as cv
    cap = cv.VideoCapture(str(path))
    try:
        width = int(cap.get(cv.CAP_PROP_FRAME_WIDTH))
        height = int(cap.get(cv.CAP_PROP_FRAME_HEIGHT))
        frames = int(cap.get(cv.CAP_PROP_FRAME_COUNT))
        fps = cap.get(cv.CAP_PROP_FPS)
        needed = max(max(c.i) for c in cuts if c.src == name) + 1
        if (width, height, fps) != (1280, 720, FPS) or frames < needed:
            raise SystemExit(f"{path} needs at least {needed} frames at 1280x720 and {FPS} fps. "
                             f"Got {frames} frames at {width}x{height} and {fps} fps.")
    finally:
        cap.release()


def check_sources():
    names = list(dict.fromkeys(c.src for c in cuts if c.src))
    missing = [name for name in names if not (TAKES / (name + '.avi')).is_file()]
    if missing:
        raise SystemExit("Missing takes. Run python3 trailer/recapture.py " + " ".join(missing))
    for name in names:
        check_take(name, TAKES / (name + '.avi'))


if __name__=='__main__':
    import csv
    with (HERE / 'cues.csv').open('w', newline='') as f:
        out=csv.writer(f, lineterminator='\n')
        out.writerow(['Cue','Take','Start frame at 30 fps','Start seconds','Frames','Source frames'])
        for c in cuts:
            out.writerow([c.name,c.src,c.start,round(c.start/30,3),c.stop-c.start,str(c.i)])
    print('frames',LENGTH,'duration',LENGTH/FPS,'lyric',beat(154),'whip',byname['wire'].time(40))
