"""Optional remix from the original song, game sounds and recorded takes."""
import argparse
from timeline import *
def mapped(b):
    base=b+10*(b>=16)+8*(b>=48)+10*(b>=63)+20*(b>=96)
    shift=0 if b<10 or b>=96 else (6 if b<=60 else 2)
    return beat(base-shift)
from functools import lru_cache
import subprocess as sp
from scipy import signal,ndimage
from scipy.io import wavfile
import math
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("song", type=Path, help="path to the original A-Trak Remix Radio Edit")
args = parser.parse_args()
check_sources()
rng=np.random.default_rng(900)
N=LENGTH*SR//FPS
t=np.arange(N)/SR
fx=np.zeros((N,2),np.float32)
root=HERE.parent / 'assets/audio/sfx'
used=set()
def audio(file):
    return np.frombuffer(sp.check_output(['ffmpeg','-loglevel','error','-i',str(file),'-vn','-ac','2','-ar',str(SR),'-f','f32le','-']),np.float32).reshape(-1,2)
def db(x): return 10**(x/20)
def filt(a,fr,kind='lowpass',o=3):
    return signal.sosfilt(signal.butter(o,fr,fs=SR,btype=kind,output='sos'),a,axis=0)
def norm(a): return a/max(np.max(abs(a)),.001)
def put(seq,at,gain,pan=0,echo=0):
    if seq.ndim==1: seq=np.stack((seq,seq),axis=1)
    ix=round(at*SR)
    def layer(x,offset,g):
        start=ix+round(offset*SR)
        s=max(0,-start)
        end=min(len(x),N-start)
        if s<end: fx[s+start:end+start]+=x[s:end]*g
    l=db(gain)
    layer(seq,0,l*np.sqrt([1-pan,1+pan]))
    if echo:
        for dl,dr,k in [(.086,.12,.25),(.22,.185,.18),(.29,.335,.09),(.53,.47,.06),(.65,.82,.043)]:
            layer(seq,dl,[l*k*echo,0])
            layer(seq,dr,[0,l*k*echo])
@lru_cache(None)
def sample(name):
    file=root/(name+'.wav')
    if not file.exists(): file=root/(name+'_1.wav')
    used.add(file)
    s,y=wavfile.read(file)
    if y.ndim>1: y=y.mean(axis=1)
    return s,norm(y.astype(float))
def hit(at,name,gain=-11,pitch=1.,pan=0.,echo=.55):
    s,y=sample(name)
    z=np.interp(np.arange(0,len(y),s*pitch/SR),np.arange(len(y)),y)
    put(z,at,gain,pan,echo)
def sync(name,i,file,gain=-11,pitch=1.,pan=0.,echo=.55):
    hit(byname[name].time(i),file,gain,pitch,pan,echo)
def bass(at,gain=-10,dur=.65,tone=47):
    x=np.arange(round(dur*SR))/SR
    wave=np.sin(2*np.pi*(tone*x+2.76*(1.-np.exp(-34*x))))*.83+np.sin(2*np.pi*(2*tone*x+1.9*(1.-np.exp(-20*x))))*.17
    put(wave*np.exp(-4.8*x/dur)*np.minimum(1,x*510),at,gain,0,.16)
def whoosh(at,dur=.42,gain=-17,pan=1):
    x=np.linspace(0,1,round(dur*SR))
    noise=rng.normal(0,1,len(x))
    d=np.exp(-((x-.60)*5.8)**2)
    a=norm(filt(noise,[111,670],'bandpass'))*.67+norm(filt(noise,[2200,7500],'bandpass'))*.33*d
    a=norm(a*d)
    put(np.stack([a*(1+pan*(.6-x)*2),a*(1-pan*(.6-x)*2)],axis=1),at-.6*dur,gain,0,.42)
def env(points): return np.interp(t,*zip(*points))
# Preserve the original tempo, including the vocal pickups before each downbeat.
track=audio(args.song)
music=track[:N].copy()
for b,skip in [(15,16)]:
    cut=round(beat(b)*SR); k=round(B*skip*SR)
    window=round(.056*SR)
    fade=np.linspace(0,1,2*window)[:,None]
    music[cut-window:cut+window]=music[cut-window:cut+window]*(1-fade)+track[cut-window+k:cut+window+k]*fade
    music[cut+window:]=track[cut+window+k:N+k]
music=filt(music,32,'highpass',2)
# The breakdown folds into the sub before the HK's servo sequence.
weight=env([(0,0),(mapped(63),0),(mapped(64.1),.79),(mapped(72),.63),(mapped(76),.79),(mapped(78),.94),(mapped(80),.98),(mapped(82),.82),(mapped(91),.30),(mapped(95.99),0)])
music=music*(1-weight[:,None])+filt(music,435)*weight[:,None]
levels=[(0,-4),(16,-5),(60,-5),(63,-5),(64,-8),(67,-7),(73,-8),(76,-11),(78,-15),(80,-18),(82,-10),(90,-6),(95,-5),(95.99,-4.8),(96,-4),(104,-3.5),(108,-4.5),(125,-4.5),(126,-4.8),(126.7,-9),(127.1,-75)]
music*=db(env([(mapped(b),v) for b,v in levels]))[:,None]
# Carry the tail of the last line into the logo.
for delay,vol in [(.227,.23),(.4545,.155),(.682,.092),(.909,.061),(1.36,.036)]:
    k=round(delay*SR)
    music[k:]+=vol*(music[:-k]*env([(0,0),(mapped(124),0),(mapped(125),1),(mapped(127),1),(mapped(127.5),0)])[:-k,None])
# On-set sound from Godot. Resolve every edit against the same time map as the picture.
for c in cuts:
    if not c.src: continue
    a=audio(TAKES / (c.src+'.avi'))
    ix=np.arange(c.start*SR//FPS,c.stop*SR//FPS)
    speed=np.interp(ix*FPS/SR,c.f,c.i)*SR/FPS
    z=np.array([np.interp(speed,np.arange(len(a)),ch) for ch in a.T]).T
    z=filt(z,85,'highpass',2)
    z=z*.12/max(np.sqrt((z*z).mean()),.065)
    fade=np.minimum(1,np.minimum(ix-ix[0],ix[-1]-ix)/(SR*.026))
    trim={'breach':-7,'cannon':-7,'strike':-5,'swarm':-5,'salvo':2,'plunge':2}.get(c.name,0)
    put(np.tanh(z*1.55)*fade[:,None],c.start/FPS,c.mix+trim,0,.22)
# Air and physical accents
hit(0,'amb_rain',-26,.85)
whoosh(mapped(0),.52,-14)
bass(mapped(0),-10,1.,46)
hit(mapped(0),'impact_steel_1',-12,.59,.2,1.55)
hit(beat(72.14),'jet_dive',-10,1.12,-.46)
sync('drop',22,'jet_ignite',-13)
sync('drop',30,'jet_land',-6,.9)
bass(byname['drop'].time(30),-9)
whoosh(byname['counter'].start/FPS,.26,-15,-1)
for j,frame in enumerate([52,53,55,57,58,60,62,63,65]):
    sync('counter',frame,'mg42_shot_'+str(1+j%3),-13,.94+j*.008,-.21,.27)
sync('counter',55,'impact_metal',-10,.9,.35)
sync('counter',59,'impact_flesh_2',-11,.89,.28)
whoosh(mapped(10),.29,-15,-1)
for fr in [20,23,25,28,31,33,50,53,56,59,61,64,67,81]:
    sync('run',fr,'mp5_shot_'+str(1+fr%4),-14,.97+(fr%4)*.02,.12,.3)
sync('run',35,'slide',-14)
sync('run',67,'slide',-14,1.15)
sync('run',28,'headshot',-14)
sync('pack',24,'dog_growl_2',-12,1,-.3)
sync('pack',36,'dog_bark',-14,1.18,.26)
sync('hound',8,'dog_snarl',-12,.91,-.1)
for i in [25,37,50,62]:
    sync('hound',i,'saiga_shot',-8,1+(i%5)*.02,.07,.62)
    bass(byname['hound'].time(i),-16,.22)
sync('bank',6,'bw6_deploy',-10,.9,-.33)
sync('bank',38,'snatch_toss',-9)
whoosh(mapped(26),.35,-12,.7)
for f,name,dbv,pitch,pan in [(42,'ricochet_1',-9,.77,.71),(53,'ricochet_3',-8,.73,-.70),(59,'bw6_hit_1',-7,.83,-.22),(68,'bw6_hit_3',-7,.74,.28)]:
    sync('bank',f,name,dbv,pitch,pan,1.05)
    sync('bank',f,'impact_metal',-14,pitch,pan)
    if f>55: bass(byname['bank'].time(f),-11,.40)
for i,name,v in [(19,'clinch_grab',-9),(24,'clinch_lock',-14),(41,'clinch_hiss',-14),(46,'clinch_thoonk',-7),(48,'clinch_beep',-11),(52,'dropkick_hit',-9),(71,'grenade_blast',-6)]:
    sync('hostage',i,name,v)
bass(mapped(35),-7,.64,54)
for i in [38,40,43,46,48,55,58,60,63,66,68,71,73,76]: sync('teak',i,'aug_shot',-15,1.,.18,.34)
sync('burn',13,'flamer_ignite',-11,.9)
sync('burn',18,'flamer_spray',-15,1.,-.27)
for i,name,vol in [(27,'nt5_shoot',-8),(31,'nt5_grab',-8),(58,'nt5_throw',-8),(63,'impact_flesh',-7)]:
    sync('throw',i,name,vol,1,-.16)
whoosh(mapped(46),.36,-14,-1)
sync('coil',4,'gx4_deploy',-10,1.,.16)
for f in (55,74):
    sync('coil',f,'gx4_shot',-7,.98,.05,1)
    bass(byname['coil'].time(f),-11,.46)
sync('scope',19,'m14_shot',-7)
sync('rupture',25,'jet_pack_hit',-8,.86)
sync('rupture',25,'jet_spinout',-11,.96)
whoosh(mapped(58),.63,-14)
sync('rupture',70,'explosion',-7,.88)
bass(mapped(60),-9)
for i in range(11,48,2): sync('belt',i,'mg42_shot_'+str(i%3+1),-14,.98,.05,.25)
# Time dilation, impacts and the second mesh throw.
sync('reflex',3,'td_in',-9,.94,-.1)
sync('reflex',5,'td_loop',-21,.97)
for n,frames in [('reflex',[20,24]),('swing',[56,60,64,69])]:
    for i,f in enumerate(frames): sync(n,f,'aug_shot_'+str(i%4+1),-12-i,.88-.05*i,.13,.35)
for n,f in [('glass',20),('swing',64),('spray',20)]:
    sync(n,f,'impact_flesh_2',-9,.68,.23)
    bass(byname[n].time(f),-11,.36,51)
sync('glass',27,'fenrir_shot_2',-11,.62,-.31)
sync('glass',37,'impact_glass',-14,.71,.35)
sync('glass',42,'impact_flesh',-13,.76,-.22)
whoosh(beat(14.75),.3,-15,-1)
sync('spray',20,'saiga_shot_2',-7,.74,-.14)
sync('spray',24,'gore_sever',-11,.7,.2)
sync('spray',48,'td_out',-15,1.3)
for f,s,g in [(27,'nt5_shoot',-10),(30,'nt5_grab',-9),(33,'mw7_deploy',-13),(49,'td_in',-9),(59,'nt5_throw',-9),(64,'mw7_swish',-10),(69,'mw7_crack',-7),(70,'mw7_cut',-8),(75,'gore_sever',-13),(99,'td_out',-13)]:
    sync('lash',f,s,g,.92 if f<59 else .78,.19 if f>60 else -.23,.72)
bass(beat(57),-10,.56,43)
whoosh(beat(56),.44,-13,-1)
# SCAR-UH. Separate the report, rear stop and return as the camera comes around.
for j,f in enumerate([11,17,22,28,33]):
    sync('heavy',f,'fenrir_shot_'+str(1+j%3),-8,.95,.09,.37)
for j,f in enumerate([39,50,72,93,114]):
    sync('bolt',f,'fenrir_shot_'+str(1+j%3),-6,.83 if j==0 else .66,(-.22 if j<2 else .22),.71)
    bass(byname['bolt'].time(f),-10,.51,46)
    if j>0:sync('bolt',f,'impact_steel_2',-14,.61,.22,.45)
    sync('bolt',f+4,'fenrir_back',-10,.77,.05)
    if j in [1,2,3]:sync('bolt',f+15,'fenrir_slam',-8,.67,-.13)
whoosh(beat(83),.58,-12)
whoosh(beat(84.6),.55,-16,-1)
# Struggle resolved. The key pulse opens into the pilot optics.
sync('link',77,'hk09_swing_3',-8,.76,-.1)
sync('link',79,'impact_metal',-8,.68,.1)
bass(beat(121.5),-8,.7,51)
sync('link',85,'hk09_walk_2',-11,.7,-.19)
sync('link',101,'sr1_scan',-15,1.34,.17)
sync('link',117,'clinch_lock',-9,1.27,-.08)
sync('swarm',122,'hk09_transfer',-6,.91)
whoosh(beat(125.93),.62,-10,-1)
bass(beat(126.5),-11,.36,54)
# Two distinct railgun reports recorded on the actual muzzle frames.
# Keep the native metallic tails. Back off the underlying charge whine.
for n,f,speed,pan in [('breach',7,1.,-.10),('cannon',26,.926,.17)]:
    shot=byname[n].time(47)
    sync(n,f,'hk09_coil',-16,1.3,pan,.19)
    hit(shot,'hk09_rail_shot',-2.1,speed,pan,.21)
    bass(shot,-7,.59,53)
    hit(shot+.132,'impact_flesh_2',-9,.81,-pan,.17)
    hit(shot+.17,'impact_steel_1',-13,.66,-pan,.33)
    hit(shot+.287,'body_fall',-13,1.26,-pan,.33)
sync('salvo',4,'jet_ignite',-12,.72)
sync('salvo',16,'jet_thrust',-17,1.18)
for j,f in enumerate([38,42,46,50]):
    sync('salvo',f,'bolter_shot_'+str(j+1),-9,1.,.27*(-1)**j)
    sync('salvo',f+8,'bolt_burst',-9,.9,-.25*(-1)**j)
sync('plunge',52,'jet_dive',-10,1.18)
whoosh(beat(142.76),.58,-10,-1)
sync('plunge',71,'jet_land_2',-7,.76)
sync('plunge',72,'explosion',-10,.68)
bass(beat(143),-7,.69,43)

# Motor sequence
whoosh(mapped(64),.86,-11,-1)
for b in [64,65.5,67,68]:
    hit(mapped(b),'hk09_walk_'+str(int(b)%4+1),-8,.72,(-1)**int(b)*.29,1.62)
    bass(mapped(b),-12,.68,43)
hit(mapped(64.5),'hk09_order',-12,.77,.27,1.)
hit(mapped(68),'hk09_swing_1',-8,.65,0,1.2)
hit(mapped(68),'hk09_load',-10,.82)
sync('rail',9,'rail_charge',-22,1.24)
sync('rail',16,'rail_shot',-8,.74,.06,1.)
sync('rail',17,'explosion_2',-10)
# Hold the street quiet under the approach. Close on the rising drive and vent release.
for i,f in enumerate([0,20,40,60,80]):
    at=byname['distance'].time(f)
    hit(at,'hk09_walk_'+str(1+i%4),-14+i,.76,(-1)**i*.16,1.7)
    bass(at,-15+i*.8,.52,43)
hit(mapped(81),'hk09_load',-7,.77,.09,1.16)
hit(mapped(84),'hk09_drive_1',-11,.79,-.26,.8)
sync('vents',142,'hk09_purge',-8,.86,.2,1.2)
sync('ignition',172,'hk09_coil',-12,.8,0.,.83)
sync('ignition',189,'hk09_drive_3',-9,.85,.12,.77)
whoosh(mapped(90)-.04,.49,-11,-1)
# Layer a rising sawtooth with the captured drives and steam.
duration=mapped(90.2)-mapped(81.)
x=np.arange(int(SR*duration))/SR
u=x/duration
pulse=1.+.085*np.sin(2*np.pi*8.8*x)
phase=2*np.pi*(43*x+185*duration*u**3/3)
zz=filt(signal.sawtooth(phase,.13)*.52+signal.sawtooth(phase*2.006)*.22+np.sin(phase*.5)*.46,1540)*pulse
put(zz*np.sin(np.pi*u)**.67,mapped(81.),-14,0,.82)
x=np.arange(int(mapped(95.99)*SR-mapped(63)*SR))/SR
put((np.sin(x*2*np.pi*46.25)+np.sin(x*2*np.pi*47.18))*.5*np.sin(np.pi*x/x[-1])**.52,mapped(63),-15)
hit(mapped(90),'hk09_saw',-7,.98,-.10,.69)
hit(mapped(90),'hk09_swing_2',-9,.87,.12,.5)
bass(mapped(90),-7,.85,51)
for i,f in enumerate([10,18,37,54,68,77]):
    sync('saw',f,'impact_metal',-11-i*.52,.93+.07*i,.13*(-1)**i,.5)
    if i in [2,4]: sync('saw',f,'hk09_swing_1',-14,1.24,-.18,.46)
whoosh(mapped(96),.36,-14,1)
sync('shock',18,'ad2_fire',-8,.9)
sync('slide',29,'slide',-12)
sync('slide',38,'fenrir_shot',-9)
sync('magnum',40,'magnum44_shot',-11)
sync('magnum',56,'magnum44_shot',-9,.89)
sync('wire',5,'mw7_deploy',-11)
sync('wire',36,'mw7_swish_2',-10,.78,.42)
sync('wire',40,'mw7_crack',-10,.88,-.21,1.)
sync('wire',41,'mw7_cut',-11,.83,-.2)
whoosh(mapped(106),.23,-13,-1)
bass(mapped(106),-11,.47,52)
sync('kick',14,'dropkick_launch',-11,.94)
sync('kick',23,'dropkick_hit',-7,.84)
bass(mapped(109.5),-9,.47)
for f in [40,78]: sync('kick',f,'spas12_shot',-7,.93,.18,1)
sync('double',12,'bw6_deploy',-11,1.,-.3)
sync('double',41,'snatch_toss',-9)
whoosh(mapped(116),.49,-14)
sync('double',68,'bw6_hit',-8,.93,-.38)
sync('double',75,'bw6_hit_2',-7,.8,.4)
sync('master',55,'boss_flex',-11,1.12)
sync('master',83,'boss_roar',-9,1.03)
sync('finish',30,'exec_grab',-10)
for i,f in enumerate((46,59,71,94)):
    sync('finish',f,'exec_punch_'+str(1+i%3),-7,.98-i*.07,.12,.76)
    bass(byname['finish'].time(f),-11,.33)
sync('finish',94,'exec_skull',-7,.86)
whoosh(mapped(127.5),.58,-9)
bass(mapped(127.5),-6,1.6,44)
hit(mapped(127.5),'hk09_cannon',-9,.53,0,1.64)
hit(mapped(128),'impact_steel_2',-24,.24,.22,1.55)
hit(mapped(129.5),'clinch_lock',-14,.62,-.19,1.42)
hit(mapped(133),'clinch_lock',-19,.66,0,.86)
# A closing sub hit, with a diffuse metallic tail instead of a hard audio cutoff.
x=np.arange(round(3.37*SR))/SR
g=mapped(127.52)
hit(g,'explosion_far',-10,.8,0,1.3)
hit(g,'impact_metal',-9,.66,-.1,1.3)
put((.66*np.sin(x*2*np.pi*46.25)+.35*np.sin(x*2*np.pi*69.29))*np.minimum(1,x*35)*np.exp(-1.6*x),g,-9)
for i in (0,1):
    z=rng.normal(0,1,len(x))
    y=norm(filt(z,[68,311],'bandpass'))+norm(filt(z,[370,2650],'bandpass'))*.29
    put(y*np.exp(-1.14*x)*np.minimum(x*50,1),g,-14,(-1)**i*.86)
fx=filt(fx,29,'highpass',2)
# Smooth the peaks on the effects bus, leave space in the centre for the vocal.
fx=np.tanh(fx*env([(0,1.34),(40.71,1.34),(41.3,.94),(54.81,.94),(55.6,1.33),(79.32,1.33),(80.12,1.)])[:,None])*.92
fade=env([(0,0),(.02,1),(mapped(133.1),1),(mapped(134.75),0)])
fx*=fade[:,None]
peak=ndimage.maximum_filter1d(np.max(abs(fx),axis=1),int(.067*SR))
duck=1.-np.minimum(.23,ndimage.uniform_filter1d(peak,3200)*.36)
# Open space for the moving bolt, the two pilot discharges and the dive.
music*=env([(0,1),(beat(80),1),(beat(82.8),.9),(beat(83.2),.66),(beat(88.75),.65),(beat(90),1),
            (beat(121),1),(beat(123),.85),(beat(125),.68),(beat(126.8),.77),
            (beat(129.35),.65),(beat(129.91),.29),(beat(130.34),.31),(beat(131.46),.73),
            (beat(133.44),.65),(beat(133.92),.29),(beat(134.37),.31),(beat(135.41),.69),
            (beat(136.7),.82),(beat(138.1),.64),(beat(139.5),.62),(beat(140.24),.87),
            (beat(142.42),.82),(beat(142.97),.46),(beat(143.28),.54),(beat(144),1)])[:,None]
music*=duck[:,None]*.94
def write(name,x): wavfile.write(BUILD / name,SR,np.int16(np.clip(x,-1,1)*32767))
write('effects.wav',fx)
write('music.wav',music)
(BUILD / 'sounds.txt').write_text(''.join(p.name+'\n' for p in sorted(used)))
both=(music+fx)*1.14
# Short lookahead with a slower release
p=np.max(abs(both),axis=1)
lim=np.maximum(1,ndimage.maximum_filter1d(p,2400)/.87)
lim=np.maximum(lim,ndimage.uniform_filter1d(lim,3600))
both=both/ndimage.uniform_filter1d(lim,710)[:,None]
write('master.wav',both)
print('peak',np.max(abs(both)), 'rms',np.sqrt(np.mean(both**2)))
