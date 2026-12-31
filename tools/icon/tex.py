import numpy as np, math
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as D
S=2048; rng=np.random.default_rng(4)
def fbm(s0,o=5):
    r=np.zeros((S,S))
    for k in range(o):
        n=rng.standard_normal((S,S)); n=G(n,s0/2**k,mode='wrap'); r+=n/n.std()/1.7**k
    return (r-r.min())/(r.max()-r.min())
def P(a,r,c=(S/2,S/2)): return (c[0]+r*math.sin(math.radians(a)),c[1]-r*math.cos(math.radians(a)))
def path(H,R):  # leg 1 on H, every turn 120 right, straight through the middle: 9 equal legs
    p=[(S/2,S/2)]; h=H
    for k in range(9):
        p.append(P(h,R,p[-1]))
        if k%3!=2: h+=120     # out, turn right 120, cross, turn right 120, back in and carry straight on
    return p
def lines(p,w,ss=1):
    im=Image.new('L',(S,S)); d=ImageDraw.Draw(im)
    for a,b in zip(p,p[1:]):
        d.line([a,b],fill=255,width=w)
        for q in(a,b): d.ellipse([q[0]-w/2,q[1]-w/2,q[0]+w/2,q[1]+w/2],fill=255)
    return np.asarray(im)/255.
if __name__=='__main__':
    H=330; R=S*.40; p=path(H,R); print([(round(x),round(y)) for x,y in p])
    d=D(lines(p,3)<.5)
    n1,n2=fbm(14),fbm(5)
    w=46
    core=np.clip((w-d+(n1-.5)*62)/10,0,1)*(.62+.38*np.clip((n2-.38)*6,0,1))
    halo=np.clip(1-d/110,0,1)*np.clip((fbm(9)-.52)*9,0,1)*.6
    f=np.clip(np.maximum(core,halo),0,1); Image.fromarray((G(f,1.2)*255).astype('u1')).save('foam.png')
    # searchlit line for the kayak version, chart ink, and engraving height
    Image.fromarray((np.clip((17-d)/3,0,1)*255).astype('u1')).save('line.png')
    q=lines(path(330,S*.40),84); Image.fromarray((G(q,2.0)*255).astype('u1')).save('groove.png')
    c=Image.open('/mnt/project-files/map-looks/game-kit/art/chart-base.jpg').convert('RGB'); print(c.size)
