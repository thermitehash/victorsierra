"""Floating sprites for the game: hull cut at the waterline, no shadow. Frames: headings across time, 5 roll angles.
Usage: KIT.py {boat|kayak} {day|night} part parts"""
import sys,os;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from real import *
what,night,a,n=sys.argv[1],sys.argv[2]=='night',int(sys.argv[3]),int(sys.argv[4])
out=f'work/kit/{what}-{sys.argv[2]}';os.makedirs(out,exist_ok=True)
reset();s=bpy.context.scene
bpy.ops.mesh.primitive_plane_add(size=40,location=(X(300),Y(200),.012));pl=bpy.context.object;pl.is_holdout=True;pl.data.materials.append(mat('#d8cfb4',.9))
o=place(rescue(night),300,200,0,.80,-.030) if what=='boat' else place(rkayak(night),300,200,0,.66,-.004)
for q in bpy.data.objects:
    if q.type=='MESH' and q!=pl:q.visible_glossy=False
if not night:world((.78,.86,1),.62);light('AREA',(-1.5,3.5,5),(3.5,-2,0),560,'#fff2de',1.3)
else:world((.09,.16,.34),.45);light('SPOT',(1.2,1.6,4.2),(3.0,-2.2,0),700,'#ffc58a',.22,54,1);light('AREA',(5.6,3.0,4.2),(6.9,-2.2,.2),165,'#f0e2d0',2.4)
s.render.film_transparent=True;s.render.use_border=s.render.use_crop_to_border=True;s.render.image_settings.color_mode='RGBA'
h=48 if what=='boat' else 40;N=24 if what=='boat' else 8
s.render.border_min_x,s.render.border_max_x=(300-h)/852,(300+h)/852;s.render.border_min_y,s.render.border_max_y=1-(200+h)/393,1-(200-h)/393
f=[(i,j) for i in range(N) for j in range(5)][a::n]
for i,j in f:
    p=f'{out}/{i:02d}{j}.png'
    if os.path.exists(p):continue
    o.rotation_euler[2]=-math.radians(i*360/N);o.rotation_euler[1]=math.radians((-6,-3,0,3,6)[j])
    for c_ in [c for c in bpy.data.objects if c.type=='CAMERA']:bpy.data.objects.remove(c_)
    render(p,852*3,24,.95)
