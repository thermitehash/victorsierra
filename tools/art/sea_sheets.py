"""Assemble the game art: sprite sheets, wake loop, sea tile."""
import numpy as np,os,math
from PIL import Image,ImageFilter
O='work/kitout';G=dict(day=(1.17,1.16),night=(1.12,1.04))
def sheet(what,n,S,cols):
    for m,(k,s) in G.items():
        at=Image.new('RGBA',(cols*5*S,n//cols*S))
        for i in range(n):
            for j in range(5):
                a=np.asarray(Image.open(f'work/kit/{what}-{m}/{i:02d}{j}.png').convert('RGBA')).astype(np.float32);al=a[...,3:]/255
                a=np.concatenate([a[...,:3]*al,al*255],-1);a=np.stack([np.asarray(Image.fromarray(a[...,c]).resize((S,S),1)) for c in range(4)],-1)
                al=a[...,3:];c=a[...,:3]/np.maximum(al/255,.02);l=c.mean(-1,keepdims=True);c=(l+(c-l)*s)*k;c=np.where(c>205,205+50*(1-np.exp(-(c-205)/50)),c)
                al=np.where(al<4,0,al)
                at.paste(Image.fromarray(np.clip(np.concatenate([c,al],-1),0,255).astype('u1')),(((i%cols)*5+j)*S,i//cols*S))
        at.save(f'{O}/{what}-sea-{m}.png');print(what,m,at.size,os.path.getsize(f'{O}/{what}-sea-{m}.png'))
if __name__=='__main__':
    sheet('boat',24,120,4);sheet('kayak',8,100,2)
    # wake: 16 frames, bow up, boat centre at (10,14) of 20 x 44 pt, 3.75 px per pt
    R=3.75;w,h=75,165;LB=24;yy,xx=np.mgrid[0:h,0:w].astype(np.float32);v=((xx+.5)/R-10)/LB;u=(14-(yy+.5)/R)/LB
    rng=np.random.default_rng(4);sst=lambda a,b,x:(lambda q:q*q*(3-2*q))(np.clip((x-a)/(b-a),0,1))
    per=10.;ny=12;nx=32;T=rng.random((ny,nx)).astype(np.float32);T2=rng.random((ny//2,nx//2)).astype(np.float32)
    def smp(T,a,b,ca):
        n,mx=T.shape;p=(b/per*n)%n;q=(a/ca)%mx;i=p.astype(int);j=q.astype(int);f=p-i;g=q-j;f=f*f*(3-2*f);g=g*g*(3-2*g)
        A=lambda i,j:T[i%n,j%mx];return (A(i,j)*(1-g)+A(i,j+1)*g)*(1-f)+(A(i+1,j)*(1-g)+A(i+1,j+1)*g)*f
    st=Image.new('LA',(w*16,h))
    for k in range(16):
        d=-.44-u;dp=np.maximum(d,0);q=d*LB-per*k/16;nz=.6*smp(T,v*LB+9,q,.7)+.4*smp(T2,v*LB+9,q,1.5)
        wid=.082+.045*np.sqrt(dp);lat=np.exp(-(np.abs(v)/wid)**2.4)
        a=lat*(sst(-.05,.05,d)*np.exp(-dp/.30)*(.62+.8*nz)+sst(0,.3,d)*np.exp(-dp/.70)*sst(.36,.74,nz)*.9)*sst(1.22,.9,dp)
        uu=u;hu=.135*np.sqrt(np.clip((.47-uu)/.42,0,1));off=np.abs(v)-hu-np.maximum(.22-uu,0)*.12
        sp=np.exp(-(off/.013)**2)*sst(.42,.28,uu)*sst(-.30,.12,uu)*sst(.35,.8,smp(T,v*LB*2,-u*LB*1.0-per*k/16,.9))*.6
        a=np.clip(a+sp,0,.85);st.paste(Image.merge('LA',[Image.new('L',(w,h),252),Image.fromarray((a*255).astype('u1'))]),(k*w,0))
    st.save(f'{O}/wake.png')
    # sea tile: 1024 px = 32 main wavelengths, wind blowing toward +x. R,G long waves 24 degrees either side of the wind, B chop
    n=1024;kf=np.fft.fftfreq(n)*n;KX,KY=np.meshgrid(kf,kf);K=np.hypot(KX,KY);K[0,0]=1e-6;k0=32
    ch=[]
    for ang,lo,hi,sp in((24,.62,1.6,17),(-24,.62,1.6,17),(0,1.7,5.0,34)):
        th=np.degrees(np.arctan2(KY,KX))-ang;r=K/k0
        A=np.exp(-(th/sp)**2)*sst(lo*.8,lo*1.15,r)*sst(hi*1.25,hi*.8,r)*r**-2.2/np.sqrt(K)
        H=A*(rng.normal(size=K.shape)+1j*rng.normal(size=K.shape));s=np.fft.ifft2(H*1j*(KX*math.cos(math.radians(ang))+KY*math.sin(math.radians(ang)))).real
        ch.append(np.clip(128+s/s.std()*36,0,255).astype('u1'))
    Image.fromarray(np.dstack(ch)).save(f'{O}/sea.png');print('sea',os.path.getsize(f'{O}/sea.png'))
