import sys,os,math
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'art'))
import boats; boats.txt=lambda *a,**k:None
from real import *
import real; real.txt=lambda *a,**k:None
what,out,px,smp=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]); I=os.path.dirname(os.path.abspath(__file__))+'/'
reset(); s=bpy.context.scene
def nodes(m): nt=m.node_tree; return nt,nt.nodes,nt.links.new,nt.nodes['Principled BSDF']
def tex(m,f,scale=10,raw=True):
    nt,N,l,p=nodes(m); g=N.new('ShaderNodeNewGeometry'); mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1/scale,1/scale,1); mp.inputs['Location'].default_value=(.5,.5,0)
    t=N.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(I+f,check_existing=True); t.extension='EXTEND'
    if raw: t.image.colorspace_settings.name='Non-Color'
    l(g.outputs['Position'],mp.inputs[0]); l(mp.outputs[0],t.inputs[0]); return t.outputs[0]
def mixc(m,f,a,b):
    nt,N,l,p=nodes(m); x=N.new('ShaderNodeMix'); x.data_type='RGBA'; l(f,x.inputs[0])
    for v,i in((a,6),(b,7)):
        if isinstance(v,str): x.inputs[i].default_value=(*hexc(v),1)
        else: l(v,x.inputs[i])
    return x.outputs[2]
def rng(m,f,lo,hi):
    nt,N,l,p=nodes(m); r=N.new('ShaderNodeMapRange'); r.inputs[3].default_value=lo; r.inputs[4].default_value=hi; l(f,r.inputs[0]); return r.outputs[0]
def P(a,r): return (r*math.sin(math.radians(a)),r*math.cos(math.radians(a)))
def sea(deep,shallow,foam=None,foamcol='#e9eee9',wave=.55,rough=.16,emit=0):
    bpy.ops.mesh.primitive_plane_add(size=1); o=bpy.context.object; q=o.modifiers.new('o','OCEAN'); q.geometry_mode='GENERATE'; q.resolution=q.viewport_resolution=22; q.spatial_size=26; q.size=.5; q.wave_scale=wave; q.wind_velocity=9; q.choppiness=1.1; q.wave_alignment=.35; q.wave_direction=math.radians(35); q.random_seed=5; q.time=3
    o.location=(0,0,-.05); m=mat(deep,rough); nt,N,l,p=nodes(m); p.inputs['IOR'].default_value=1.33
    g=N.new('ShaderNodeNewGeometry'); sp=N.new('ShaderNodeSeparateXYZ'); l(g.outputs['Position'],sp.inputs[0]); r=N.new('ShaderNodeMapRange'); r.inputs[1].default_value=-.25; r.inputs[2].default_value=.25; l(sp.outputs[2],r.inputs[0])
    c=mixc(m,r.outputs[0],deep,shallow)
    if foam:
        f=tex(m,foam); c=mixc(m,f,c,foamcol); l(rng(m,f,rough,.85),p.inputs['Roughness'])
        if emit: l(rng(m,f,0,emit),p.inputs['Emission Strength']); p.inputs['Emission Color'].default_value=(*hexc(foamcol),1)
    l(c,p.inputs['Base Color'])
    n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=5; n.inputs['Detail'].default_value=6; b=N.new('ShaderNodeBump'); b.inputs['Strength'].default_value=.25; b.inputs['Distance'].default_value=.06; l(g.outputs['Position'],n.inputs['Vector']); l(n.outputs[0],b.inputs['Height']); l(b.outputs[0],p.inputs['Normal'])
    o.data.materials.append(m); return o
ex=0
if what in('A','Ad'):   # chart table
    m=mat('#efe5cd',.85); nt,N,l,p=nodes(m); c=tex(m,'chartA2.png' if what=='A' else 'chartAd.png',12,False); l(c,p.inputs['Base Color']); bpy.ops.mesh.primitive_plane_add(size=14); bpy.context.object.data.materials.append(m)
    group(rescue(),(*P(150,2.15),.02),-math.radians(330),4.3)
    world((.78,.86,1),.45); light('AREA',(-7,6,7),(0,0,0),1500,'#ffe6c2',1.6); ex=1.25 if what=='A' else 1.0
elif what=='Bm':
    s.render.film_transparent=True; world((.8,.8,.8),.9); light('AREA',(-8,7,9),(0,0,0),1800,'#ffffff',3.5); ex=.6; group(rescue(),(*P(150,2.05),.02),-math.radians(330),4.4)
elif what in('B','Bd','Bt'):
    if what=='B': sea('#06283b','#11586b','foam.png',wave=.42,rough=.30); world((.55,.72,.95),.6); light('AREA',(-8,7,9),(0,0,0),2500,'#ffe9cf',3.5); ex=.75
    elif what=='Bd': sea('#03141f','#08303f','foam.png',wave=.42,rough=.34,foamcol='#dfe6e6'); world((.30,.45,.72),.55); light('AREA',(-8,7,9),(0,0,0),1700,'#dfe8ff',3.5); ex=.6
    else: sea('#020507','#06090b','foam.png',wave=.30,rough=.6,foamcol='#ffffff'); world((.6,.6,.6),.5); light('AREA',(-8,7,9),(0,0,0),2500,'#ffffff',3.5); ex=.8
    group(rescue(what=='Bd'),(*P(150,2.05),.02),-math.radians(330),4.4)
elif what=='C': # empty kayak adrift at the datum, night
    sea('#072a40','#125068','line.png','#efe6cf',.55,.24,emit=.25); group(rkayak(),(0,0,.05),-math.radians(8),6.6)
    world((.16,.32,.55),1.0); light('SPOT',(-3.5,5,11),(0,0,0),5200,'#ffe2b8',1.2,50,1); ex=.7
elif what=='D': # matte black radio casing, pattern cut into it and filled
    m=worn('#1c1e20',.62,0,.05,dirtamt=.06,bump=.3,bscale=26); bpy.ops.mesh.primitive_grid_add(x_subdivisions=1000,y_subdivisions=1000,size=11); o=bpy.context.object
    im=bpy.data.images.load(I+'groove.png'); im.colorspace_settings.name='Non-Color'; import numpy as np
    W=im.size[0]; A=np.array(im.pixels[:]).reshape(W,W,-1)[...,0]; co=np.empty(len(o.data.vertices)*3,'f'); o.data.vertices.foreach_get('co',co); co=co.reshape(-1,3)
    ix=np.clip(((co[:,0]/10+.5)*W).astype(int),0,W-1); iy=np.clip(((co[:,1]/10+.5)*W).astype(int),0,W-1); co[:,2]=-.24*A[iy,ix]; o.data.vertices.foreach_set('co',co.ravel()); o.data.update()
    for f in o.data.polygons: f.use_smooth=True
    nt,N,l,p=nodes(m); old=p.inputs['Base Color'].links[0].from_socket; f=tex(m,'groove.png'); r=N.new('ShaderNodeMapRange'); r.inputs[1].default_value=.72; r.inputs[2].default_value=.9; l(f,r.inputs[0])
    l(mixc(m,r.outputs[0],old,mixc(m,tex(m,'sector.png'),'#d9d3c2','#e0561a')),p.inputs['Base Color']); o.data.materials.append(m)
    st=worn('#a9aeb0',.35,1,.08); 
    world((.7,.8,1),.35); light('AREA',(-6,7,5),(0,0,0),1500,'#fff0dc',2.0); ex=.6
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=10; o=bpy.data.objects.new('c',cam); o.location=(0,0,20); bpy.context.collection.objects.link(o); s.camera=o
s.render.engine='CYCLES'; s.cycles.samples=smp; s.cycles.use_denoising=True; s.cycles.max_bounces=5; s.render.resolution_x=s.render.resolution_y=px; s.render.filepath=out; s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Punchy'; s.view_settings.exposure=ex; bpy.ops.render.render(write_still=True)
