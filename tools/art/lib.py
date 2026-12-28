import bpy,math,sys,os
from mathutils import Vector
T='/tmp/g/tex/';F=__import__('os').environ.get('VS_FONTS','/tmp/g/f/')
TILT=math.radians(20);C=math.cos(TILT)
def X(x):return x/100
def Y(y):return -y/100/C
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene;w=bpy.data.worlds.new('w');s.world=w;w.use_nodes=True;return s
def world(col,st):
    b=bpy.context.scene.world.node_tree.nodes['Background'];b.inputs[0].default_value=(*col,1);b.inputs[1].default_value=st
def hexc(h):
    h=h.lstrip('#');f=lambda c:(c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4);return tuple(f(int(h[i:i+2],16)/255) for i in(0,2,4))
def mat(col='#888888',rough=.5,metal=0,emit=0,img=None,bump=0,bscale=200,coat=0,alpha=False,emcol=None):
    m=bpy.data.materials.new('m');m.use_nodes=True;nt=m.node_tree;p=nt.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value=(*hexc(col),1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal;p.inputs['Coat Weight'].default_value=coat
    if img:
        t=nt.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(img,check_existing=True);nt.links.new(t.outputs[0],p.inputs['Base Color'])
        if emit:nt.links.new(t.outputs[0],p.inputs['Emission Color'])
        if alpha:nt.links.new(t.outputs[1],p.inputs['Alpha'])
    elif emit:p.inputs['Emission Color'].default_value=(*hexc(emcol or col),1)
    p.inputs['Emission Strength'].default_value=emit
    if bump:
        n=nt.nodes.new('ShaderNodeTexNoise');n.inputs['Scale'].default_value=bscale;n.inputs['Detail'].default_value=3;tc=nt.nodes.new('ShaderNodeTexCoord');nt.links.new(tc.outputs['Object'],n.inputs['Vector'])
        b=nt.nodes.new('ShaderNodeBump');b.inputs['Strength'].default_value=bump;b.inputs['Distance'].default_value=.02;nt.links.new(n.outputs[0],b.inputs['Height']);nt.links.new(b.outputs[0],p.inputs['Normal'])
    return m
def wood(c1,c2,rough=.45,scale=1.2,rot=0):
    m=mat(c1,rough,coat=.15);nt=m.node_tree;p=nt.nodes['Principled BSDF'];tc=nt.nodes.new('ShaderNodeTexCoord');mp=nt.nodes.new('ShaderNodeMapping');mp.inputs['Scale'].default_value=(scale*.35,scale*6,scale);mp.inputs['Rotation'].default_value[2]=rot
    n=nt.nodes.new('ShaderNodeTexNoise');n.inputs['Scale'].default_value=2.2;n.inputs['Detail'].default_value=9;n.inputs['Distortion'].default_value=.6
    r=nt.nodes.new('ShaderNodeValToRGB');r.color_ramp.elements[0].position=.35;r.color_ramp.elements[1].position=.68;r.color_ramp.elements[0].color=(*hexc(c1),1);r.color_ramp.elements[1].color=(*hexc(c2),1)
    l=nt.links.new;l(tc.outputs['Object'],mp.inputs[0]);l(mp.outputs[0],n.inputs['Vector']);l(n.outputs[0],r.inputs[0]);l(r.outputs[0],p.inputs['Base Color']);return m
def link(o,m=None):
    bpy.context.collection.objects.link(o) if o.name not in bpy.context.collection.objects else None
    if m:o.data.materials.append(m)
    return o
def box(x0,y0,x1,y1,z,h,m,bev=.03,seg=4,rot=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=((X(x0)+X(x1))/2,(Y(y0)+Y(y1))/2,z+h/2),rotation=(0,0,rot));o=bpy.context.object;o.scale=(X(x1-x0),(y1-y0)/100/C,h);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bev:
        b=o.modifiers.new('b','BEVEL');b.width=bev;b.segments=seg
        for f in o.data.polygons:f.use_smooth=True
    o.data.materials.append(m);return o
def cyl(x,y,r,z,h,m,bev=.02,stretch=True,verts=64,r2=None):
    if r2 is None:bpy.ops.mesh.primitive_cylinder_add(radius=r/100,depth=h,vertices=verts,location=(X(x),Y(y),z+h/2))
    else:bpy.ops.mesh.primitive_cone_add(radius1=r/100,radius2=r2/100,depth=h,vertices=verts,location=(X(x),Y(y),z+h/2))
    o=bpy.context.object
    if stretch:o.scale[1]=1/C
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    for f in o.data.polygons:f.use_smooth=len(f.vertices)==4
    if bev:b=o.modifiers.new('b','BEVEL');b.width=bev;b.segments=3;b.limit_method='ANGLE'
    o.data.materials.append(m);return o
def sheet(x0,y0,x1,y1,z,m,curl=0,rot=0,sub=40):
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=sub,y_subdivisions=sub,size=1,location=((X(x0)+X(x1))/2,(Y(y0)+Y(y1))/2,z),rotation=(0,0,rot));o=bpy.context.object;o.scale=(X(x1-x0),(y1-y0)/100/C,1);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    w=X(x1-x0)/2;h=(y1-y0)/200/C
    if curl:
        for v in o.data.vertices:
            a=max(0,abs(v.co.x)/w-.8)/.2;b=max(0,abs(v.co.y)/h-.8)/.2;v.co.z+=curl*(a*b)**1.5+curl*.12*(math.sin(v.co.x*2.1+v.co.y)*.5+.5)
    for f in o.data.polygons:f.use_smooth=True
    o.data.materials.append(m);return o
def text(s,x,y,z,size,font,m,ext=.006,align='CENTER',va='CENTER',rot=0):
    c=bpy.data.curves.new('t','FONT');c.body=s;c.font=bpy.data.fonts.load(F+font,check_existing=True);c.size=size/100;c.extrude=ext;c.align_x=align;c.align_y=va
    o=bpy.data.objects.new('t',c);o.location=(X(x),Y(y),z);o.scale[1]=1/C;o.rotation_euler[2]=rot;return link(o,m)
def tube(pts,r,m,cyc=False,smooth=True):
    c=bpy.data.curves.new('c','CURVE');c.dimensions='3D';c.bevel_depth=r;c.bevel_resolution=4;s=c.splines.new('NURBS' if smooth else 'POLY');s.points.add(len(pts)-1)
    for i,p in enumerate(pts):s.points[i].co=(*p,1)
    if smooth:s.use_endpoint_u=True;s.order_u=3
    s.use_cyclic_u=cyc
    o=bpy.data.objects.new('c',c);return link(o,m)
def mesh(v,f,m,smooth=False):
    d=bpy.data.meshes.new('d');d.from_pydata(v,[],f);d.update();o=bpy.data.objects.new('d',d)
    if smooth:
        for p in d.polygons:p.use_smooth=True
    return link(o,m)
def group(objs,loc,rotz=0,scale=1):
    e=bpy.data.objects.new('e',None);bpy.context.collection.objects.link(e)
    for o in objs:o.parent=e
    e.location=loc;e.rotation_euler[2]=rotz;e.scale=(scale,)*3;return e
def boat(loc,hdg,scale,mats):
    """fictional rescue boat: grey deck, orange float collar, white cabin; bow +Y"""
    hullm,col,cab,glass,dark=mats;out=[]
    pr=[(-.10,-.32),(-.115,-.1),(-.11,.1),(-.075,.24),(0,.36),(.075,.24),(.11,.1),(.115,-.1),(.10,-.32)]
    v=[(x,y,.02) for x,y in pr]+[(x*.95,y*.97,.10) for x,y in pr];n=len(pr);f=[tuple(range(n,2*n)),tuple(range(n-1,-1,-1))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    out.append(mesh(v,f,hullm));out.append(tube([(x*1.05,y*1.02,.09) for x,y in pr],.03,col))
    def bx(x,y,z,sx,sy,sz,m,b=.012):
        bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z));o=bpy.context.object;o.scale=(sx,sy,sz);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);q=o.modifiers.new('b','BEVEL');q.width=b;q.segments=3;o.data.materials.append(m);out.append(o)
    bx(0,-.01,.17,.15,.22,.13,cab);bx(0,-.01,.185,.156,.17,.05,glass,.005);bx(0,.0,.19,.12,.228,.05,glass,.005);bx(0,-.02,.245,.13,.17,.018,cab);bx(0,-.04,.27,.10,.025,.02,dark,.004)
    bx(-.045,-.35,.12,.05,.07,.10,dark);bx(.045,-.35,.12,.05,.07,.10,dark)
    return group(out,loc,-math.radians(hdg),scale)
def kayak(loc,hdg,scale,m,dark):
    v=[];f=[];N=24;M=10
    for i in range(N+1):
        t=i/N*2-1;w=.055*(1-abs(t)**2.2)+.001
        for j in range(M):a=j/M*2*math.pi;v.append((w*math.cos(a),t*.36,.045+.035*math.sin(a)*(1-abs(t)**3*.6)+.03*abs(t)**4))
    for i in range(N):
        for j in range(M):f.append((i*M+j,i*M+(j+1)%M,(i+1)*M+(j+1)%M,(i+1)*M+j))
    a=mesh(v,f,m,True);bpy.ops.mesh.primitive_uv_sphere_add(radius=1,location=(0,-.02,.072));o=bpy.context.object;o.scale=(.032,.075,.014);o.data.materials.append(dark)
    return group([a,o],loc,-math.radians(hdg),scale)
def light(kind,loc,target,energy,col,size=1,angle=60,blend=.6):
    d=bpy.data.lights.new('l',kind);d.energy=energy;d.color=hexc(col)
    if kind=='AREA':d.size=size
    elif kind=='SPOT':d.spot_size=math.radians(angle);d.spot_blend=blend;d.shadow_soft_size=size
    elif kind=='SUN':d.angle=math.radians(size)
    else:d.shadow_soft_size=size
    o=bpy.data.objects.new('l',d);o.location=loc;o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler();bpy.context.collection.objects.link(o);return o
def render(out,w=852,samples=32,exposure=0,look='AgX - Punchy',tilt=TILT,transform='AgX'):
    s=bpy.context.scene;cam=bpy.data.cameras.new('c');cam.type='ORTHO';cam.ortho_scale=8.52;o=bpy.data.objects.new('c',cam);t=Vector((4.26,-1.965/C,0));o.location=t+Vector((0,-math.sin(tilt)*20,math.cos(tilt)*20));o.rotation_euler=(tilt,0,0);bpy.context.collection.objects.link(o);s.camera=o
    s.render.engine='CYCLES';s.cycles.samples=samples;s.cycles.use_denoising=True;s.cycles.denoiser='OPENIMAGEDENOISE';s.cycles.max_bounces=5;s.cycles.use_adaptive_sampling=True;s.cycles.sample_clamp_indirect=4
    s.render.resolution_x=w;s.render.resolution_y=round(w*393/852);s.render.filepath=out;s.view_settings.view_transform=transform
    try:s.view_settings.look=look
    except Exception as e:print(e)
    s.view_settings.exposure=exposure;bpy.ops.render.render(write_still=True)
