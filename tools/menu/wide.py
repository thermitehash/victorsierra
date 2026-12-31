# The main menu's picture, App/Resources/Art/menu-sea.jpg (saved as JPEG, quality 88), in the look Heather loves. Uses the water, boats and lights of tools/icon/scene.py.
#   python3 wake.py 4.5 1.65 -108 4800 && python3 wide.py W OUT.png 2622 96     (in a scratch folder, where foam.png is)
import sys,os,math
IC=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','icon'); src=open(os.path.join(IC,'scene.py')).read().split('\nex=0\n')[0].replace('os.path.dirname(os.path.abspath(__file__))',repr(IC),1).replace("I=os.path.dirname(os.path.abspath(__file__))+'/'","I=os.getcwd()+'/'")
exec(src)
px=int(sys.argv[3]); smp=int(sys.argv[4])
q=sea('#06283b','#125a6d','foam.png',wave=.40,rough=.34).modifiers['o']; q.spatial_size=40; q.resolution=q.viewport_resolution=30
for m in bpy.data.materials:
    if m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type=='MAPPING': n.inputs['Scale'].default_value=(1/20,1/20,1)
bx,by,h=3.6,1.0,-108
group(rescue(),(bx,by,.02),-math.radians(h),4.2)
group(rkayak(),(-1.5,-2.0,.05),-math.radians(38),4.1)
world((.55,.72,.95),.6); light('AREA',(-9,7,8),(0,0,0),3000,'#ffdfb8',4.5)
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=16; o=bpy.data.objects.new('c',cam); o.location=(0,0,20); bpy.context.collection.objects.link(o); s.camera=o
s.render.engine='CYCLES'; s.cycles.samples=smp; s.cycles.use_denoising=True; s.cycles.max_bounces=5; s.render.resolution_x=px; s.render.resolution_y=px*402//874; s.render.filepath=out; s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Punchy'; s.view_settings.exposure=.85; bpy.ops.render.render(write_still=True)
