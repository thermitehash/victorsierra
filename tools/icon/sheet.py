from PIL import Image, ImageDraw
def rnd(im,n):
    im=im.convert('RGB').resize((n*4,)*2,Image.LANCZOS); m=Image.new('L',im.size); ImageDraw.Draw(m).rounded_rectangle([0,0,n*4-1,n*4-1],n*4*.225,fill=255); im.putalpha(m); return im.resize((n,n),Image.LANCZOS)
if __name__=='__main__':
    o=Image.new('RGB',(1340,1500),'#808890')
    for i,k in enumerate('ABCD'):
        im=Image.open(f'd{k}.png'); x,y=i%2*670+15,i//2*750+15
        o.paste(rnd(im,560),(x,y),rnd(im,560))
        for n,q in((180,0),(120,200),(80,340),(58,440)): r=rnd(im,n); o.paste(r,(x+q,y+565),r)
    o.save('sheet.png')
