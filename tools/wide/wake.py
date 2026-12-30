# The rescue boat's wake, as foam.png: a churned track behind it and two spreading arms.
# python3 wake.py STERN_X STERN_Y HEADING PIXELS   (run in a scratch folder; the scene is 20 units wide)
import sys
import numpy as np
from PIL import Image, ImageFilter
N=int(sys.argv[4]) if len(sys.argv)>4 else 2400; S=20.0; K=N/2400
rng=np.random.default_rng(7)
def noise(sig,seed):
    r=np.random.default_rng(seed).random((N,N))*255
    a=np.asarray(Image.fromarray(r.astype('uint8')).filter(ImageFilter.GaussianBlur(sig*K)),float); return (a-a.min())/(np.ptp(a)+1e-6)
n=.5*noise(3,1)+.3*noise(9,2)+.2*noise(26,3); n=(n-n.mean())/n.std()
y,x=np.mgrid[0:N,0:N]; X=(x/N-.5)*S; Y=(.5-y/N)*S
bx,by,h=[float(v) for v in sys.argv[1:4]]          # stern, and heading in degrees from north
c,s=np.cos(np.radians(h)),np.sin(np.radians(h)); dx,dy=X-bx,Y-by
back=-(dx*s+dy*c); side=dx*c-dy*s
side=side+.12*np.sin(back*.8)*np.clip(back/6,0,1)
f=np.zeros((N,N)); on=back>-.2
w=.42+.05*back
f+=on*np.exp(-(side/w)**4)*np.exp(-np.clip(back,0,None)/7)*1.0
b2=back+3.6                                          # the arms start at the bow
arm=.10+.30*b2; aw=.07+.05*np.clip(b2,0,None)
f+=(b2>.3)*(np.exp(-((np.abs(side)-arm)/aw)**2))*np.exp(-np.clip(b2,0,None)/6.5)*.95
f=np.clip(f*1.5+ .42*n*np.sqrt(np.clip(f,0,1)) - .28,0,1); f=f*f*(3-2*f)
Image.fromarray((f*255).astype('uint8')).filter(ImageFilter.GaussianBlur(K)).convert('RGB').save('foam.png')
