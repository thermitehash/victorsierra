import sys
from present import grade,tint,rnd,F
from PIL import Image,ImageDraw,ImageOps
o=sys.argv[1]
a=grade(Image.open('fB.png'),1.08,1.15); b=grade(Image.open('fBd.png'),1.04,1.12); g=ImageOps.autocontrast(Image.open('fBt.png').convert('L'),cutoff=(1,.5))
a.save(o+'/icon.png'); b.save(o+'/icon-dark.png'); g.save(o+'/icon-tinted.png')
c=Image.new('RGB',(1900,1000),'#3b4349'); d=ImageDraw.Draw(c)
for i,(im,t) in enumerate(((a,'Standard'),(b,'Dark'),(tint(g.convert('RGB')),'Tinted (blue as an example)'))):
    x=40+i*620; d.text((x,30),t,font=F(42),fill='#f1ede2'); r=rnd(im,580); c.paste(r,(x,100),r)
    for n,q in((180,0),(120,210),(87,360),(60,477)): r=rnd(im,n); c.paste(r,(x+q,730),r)
c.save(o+'/icon-preview.jpg',quality=91)
