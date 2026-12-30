import sys,numpy as np
from PIL import Image,ImageOps
from scipy.ndimage import gaussian_filter as G,distance_transform_edt as D
from present import tint,rnd
bg=np.asarray(ImageOps.autocontrast(Image.open('fBt.png').convert('L'),cutoff=(1,.5))).astype('f')/255
b=np.asarray(Image.open('fBm.png').convert('RGBA')).astype('f')/255; al=b[...,3]; rgb=b[...,:3]; l=rgb.mean(-1)
org=np.clip((rgb[...,0]-rgb[...,2]-.12)/.15,0,1)           # collar
boat=np.clip(l*1.15,0,1)**1.25; boat=boat*(1-org)+np.clip(.62+l*.75,0,1)*org
deck=(1-org)*(l<.42); boat=np.where(deck>0,boat*.55,boat)
gap=np.clip((17-D(al<.5))/2.5,0,1)                         # dark outline round the hull
o=bg*(1-gap*.93); o=o*(1-al)+boat*al
im=Image.fromarray((np.clip(o,0,1)*255).astype('u1')); im.save(sys.argv[1])
s=Image.new('RGB',(1500,620),'#3b4349')
for i,q in enumerate((Image.open('/mnt/project-files/app-icon/final/icon-tinted.png').convert('RGB'),im.convert('RGB'))):
    q=tint(q); r=rnd(q,560); s.paste(r,(i*750+10,30),r); y=30
    for n in(120,87,60): r=rnd(q,n); s.paste(r,(i*750+590,y),r); y+=n+20
s.save('tcmp.png')
