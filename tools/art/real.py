from boats import *
def worn(col,rough=.6,metal=0,var=.16,dirt='#3a342c',dirtamt=.18,scale=9,bump=.05,bscale=220,chip=None,chipw=.012,emit=0,rv=.18):
    """painted or moulded surface: uneven tone, uneven sheen, a little grime, optional chipped edges"""
    m=mat(col,rough,metal,emit=emit);nt=m.node_tree;N=nt.nodes;l=nt.links.new;p=N['Principled BSDF'];tc=N.new('ShaderNodeTexCoord')
    def noise(sc,det=6,dis=.3):
        n=N.new('ShaderNodeTexNoise');n.inputs['Scale'].default_value=sc;n.inputs['Detail'].default_value=det;n.inputs['Distortion'].default_value=dis;l(tc.outputs['Object'],n.inputs['Vector']);return n.outputs[0]
    def ramp(i,a,b,lo=0,hi=1):
        r=N.new('ShaderNodeMapRange');r.inputs[1].default_value=a;r.inputs[2].default_value=b;r.inputs[3].default_value=lo;r.inputs[4].default_value=hi;l(i,r.inputs[0]);return r.outputs[0]
    def mix(f,a,b):
        x=N.new('ShaderNodeMix');x.data_type='RGBA';(l(f,x.inputs[0]) if not isinstance(f,float) else setattr(x.inputs[0],'default_value',f))
        for s,i in((a,6),(b,7)):
            if isinstance(s,str):x.inputs[i].default_value=(*hexc(s),1)
            else:l(s,x.inputs[i])
        return x.outputs[2]
    c=hexc(col);h=N.new('ShaderNodeHueSaturation');h.inputs['Color'].default_value=(*c,1);l(ramp(noise(scale),.3,.7,1-var,1+var),h.inputs['Value'])
    out=mix(ramp(noise(scale*2.3,8,.8),.52,.78,0,dirtamt),h.outputs[0],dirt)
    l(ramp(noise(scale*1.7,5),.3,.7,max(.05,rough-rv),min(1,rough+rv)),p.inputs['Roughness'])
    if chip:
        bv=N.new('ShaderNodeBevel');bv.samples=4;bv.inputs['Radius'].default_value=chipw;g=N.new('ShaderNodeNewGeometry');d=N.new('ShaderNodeVectorMath');d.operation='DOT_PRODUCT';l(bv.outputs[0],d.inputs[0]);l(g.outputs['Normal'],d.inputs[1])
        e=ramp(d.outputs['Value'],.985,.90);nn=ramp(noise(26,8),.48,.60);mu=N.new('ShaderNodeMath');mu.operation='MULTIPLY';l(e,mu.inputs[0]);l(nn,mu.inputs[1]);out=mix(mu.outputs[0],out,chip);l(mu.outputs[0],p.inputs['Metallic'])
    l(out,p.inputs['Base Color'])
    if bump:
        n=N.new('ShaderNodeTexNoise');n.inputs['Scale'].default_value=bscale;n.inputs['Detail'].default_value=2;l(tc.outputs['Object'],n.inputs['Vector']);b=N.new('ShaderNodeBump');b.inputs['Strength'].default_value=bump;b.inputs['Distance'].default_value=.01;l(n.outputs[0],b.inputs['Height']);l(b.outputs[0],p.inputs['Normal'])
    return m
def rescue(night=False):
    al=worn('#8f979a',.48,.75,.10,dirtamt=.25,scale=14);org=worn('#c8501c',.72,0,.10,'#5a2a17',.30,scale=10,bump=.10,bscale=300,emit=0);dark=worn('#1c1e20',.75);deck=worn('#4a5053',.95,0,.12,'#6b665b',.25,scale=16,bump=.6,bscale=420)
    wh=worn('#d9d8d0',.5,0,.05,'#8b8371',.22,scale=16,bump=.02);gl=mat('#0a1116',.12,coat=.3,emit=.25 if night else 0,emcol='#ffb060');st=worn('#a9aeb0',.35,1,.08);cowl=worn('#2a2d30',.45,0,.08,'#6d6a62',.12);blue=mat('#24489c',.3,emit=8 if night else .05);lamp=mat('#e9e4d4',.3,emit=22 if night else .1);redl=mat('#8e1c14',.35,emit=7 if night else 0);grn=mat('#146b3b',.35,emit=7 if night else 0);ink=mat('#1d2226',.6)
    wf=.86;hw=lambda t:hullw(t)*wf;L0,L1=-.40,.48;Y_=lambda t:L0+(L1-L0)*t
    def b():
        N=30;secs=[];d=[]
        for i in range(N+1):
            t=i/N*.995;w=hw(t);y=Y_(t);h=sheer(t);secs.append([(-w,y,h),(-w*.9,y,.03),(-w*.3,y,.03*max(0,t-.7)),(w*.3,y,.03*max(0,t-.7)),(w*.9,y,.03),(w,y,h)])
            t=.015+i/N*.945;w=hw(t)-.006;d.append([(-max(w,.004),Y_(t),sheer(t)+.0015),(max(w,.004),Y_(t),sheer(t)+.0015)])
        loft(secs,al);loft(d,deck,cap=False,close=False)
        pts=[(-hw(t)*1.03,Y_(t),sheer(t)+.002) for t in[i/36 for i in range(36)]]
        path=pts+[(-.024,Y_(.990),sheer(1)+.005),(0,Y_(1.0),sheer(1)+.006),(.024,Y_(.990),sheer(1)+.005)]+[(-x,y,z) for x,y,z in pts[::-1]]
        tube(path,.0195,org);tube([(x*1.145,y+(.004 if y>.3 else 0),z-.005) for x,y,z in path],.0045,dark);tube([(x*.86,y-(.012 if y>.3 else 0),z+.006) for x,y,z in path],.0022,st)
        for t in(.0,.10,.20,.30,.40,.50,.60,.70,.80):
            for s in(-1,1):
                bpy.ops.mesh.primitive_torus_add(major_radius=.0197,minor_radius=.0008,major_segments=20,minor_segments=5,location=(s*hw(t)*1.03,Y_(t)+.003,sheer(t)+.002),rotation=(math.pi/2,0,0));bpy.context.object.data.materials.append(dark)
        def plan(sx,y0,y1,ch,z):return [(x,y,z) for x,y in((-sx,y0),(-sx,y1-ch),(-sx+ch*.62,y1),(sx-ch*.62,y1),(sx,y1-ch),(sx,y0))]
        z0=.100
        loft([plan(.066,-.150,.128,.045,z0),plan(.064,-.149,.116,.044,z0+.050)],wh,bev=.0025);loft([plan(.0638,-.148,.115,.043,z0+.050),plan(.056,-.142,.066,.036,z0+.106)],gl,smooth=False)
        B=plan(.0648,-.1495,.1165,.044,z0+.050);T=plan(.0568,-.143,.067,.036,z0+.107)
        for i in range(6):tube([B[i],T[i]],.0028,wh,smooth=False)
        for s in(-1,1):
            for y in(-.075,.0):tube([(s*.0645,y,z0+.05),(s*.0568,y-.004,z0+.107)],.0026,wh,smooth=False)
        for x in(-.0125,.0125):tube([(x*1.2,.1165,z0+.05),(x,.0675,z0+.107)],.0020,wh,smooth=False)
        for x in(-.024,.0,.024):tube([(x,.114,z0+.055),(x+.008,.080,z0+.096)],.0010,dark,smooth=False)
        loft([plan(.063,-.158,.080,.038,z0+.106),plan(.062,-.157,.078,.038,z0+.117)],wh,bev=.003);zr=z0+.1175
        txt('29',0,.012,zr,.046,ink,'BSCBold.ttf',ext=.0003)
        # roof kit: hatch, light bar, floodlights, grab rails
        bx(0,-.045,zr+.003,.045,.040,.006,wh,.002);bx(0,-.045,zr+.0065,.036,.031,.002,gl,.001)
        bx(0,.058,zr+.005,.070,.010,.010,dark,.002)
        for s in(-1,1):bx(s*.024,.058,zr+.0075,.018,.0085,.009,blue,.002);tube([(s*.052,-.10,zr),(s*.052,-.095,zr+.010),(s*.052,.03,zr+.010),(s*.052,.035,zr)],.0016,st);bx(s*.045,.063,zr+.006,.010,.007,.010,lamp,.002)
        for s in(-1,1):tube([(s*.052,-.165,z0+.02),(s*.050,-.150,zr+.03),(s*.036,-.135,zr+.055),(0,-.132,zr+.058)],.0038,st)
        bx(0,-.132,zr+.060,.060,.022,.005,st,.002);cy(0,-.132,zr+.071,.0225,.017,wh,.005);bx(.040,-.132,zr+.068,.010,.010,.014,dark,.002);cy(-.040,-.132,zr+.069,.005,.014,wh,.001);cy(0,-.132,zr+.093,.0015,.03,st,0);cy(0,-.132,zr+.110,.0035,.006,lamp,.001)
        for s,q in((-1,.20),(1,.15)):tube([(s*.058,-.12,zr),(s*.063,-.16,zr+q)],.0010,dark,smooth=False)
        for s,m in((-1,redl),(1,grn)):bx(s*.0615,.040,zr-.004,.005,.010,.006,m,.001)
        # foredeck
        bx(0,.205,sheer(.7)+.000,.052,.050,.008,al,.003);cy(.018,.205,sheer(.7)+.005,.0035,.004,dark,.001)
        cy(0,.345,sheer(.86)+.012,.0055,.030,st,.002);bx(0,.345,sheer(.86)+.022,.026,.004,.004,st,.001);bx(0,.405,sheer(.93)+.004,.018,.028,.006,al,.002)
        bpy.ops.mesh.primitive_torus_add(major_radius=.013,minor_radius=.0035,location=(0,.280,sheer(.78)+.002));bpy.context.object.data.materials.append(worn('#cfc7ad',.9))
        for s in(-1,1):
            tube([(s*.074,.10,.11),(s*.073,.10,.160),(s*.060,.24,.172),(s*.030,.36,.178),(0,.398,.178)],.0019,st)
            for y,x in((.165,.068),(.235,.061),(.31,.045)):tube([(s*x,y,.115),(s*x,y,.170)],.0015,st,smooth=False)
        # aft deck
        for s in(-1,1):bx(s*.037,-.205,.108,.052,.060,.008,al,.003);bx(s*.037,-.186,.113,.012,.003,.002,dark,0)
        for s in(-1,1):cy(s*.019,-.268,.13,.0035,.055,st,.001)
        bx(0,-.268,.155,.055,.005,.005,st,.001)
        bpy.ops.mesh.primitive_torus_add(major_radius=.016,minor_radius=.0042,location=(.058,-.262,.108));bpy.context.object.data.materials.append(org)
        bx(-.056,-.270,.114,.020,.034,.020,worn('#b8b6ab',.6),.003)
        for s in(-1,1):tube([(s*.086,-.165,.11),(s*.086,-.165,.150),(s*.086,-.335,.150),(s*.086,-.335,.11)],.0018,st,smooth=False)
        for s in(-1,1):
            x=s*.036;S=[]
            for k,(w_,y0,y1,z) in enumerate(((.017,-.452,-.392,.055),(.021,-.470,-.388,.10),(.0215,-.473,-.390,.150),(.0190,-.468,-.394,.170),(.0125,-.456,-.404,.177))):
                S.append([(x+w_*abs(math.cos(a*math.pi/10))**.55*(1 if math.cos(a*math.pi/10)>0 else -1),(y0+y1)/2+(y1-y0)/2*abs(math.sin(a*math.pi/10))**.55*(1 if math.sin(a*math.pi/10)>0 else -1),z) for a in range(20)])
            loft(S,cowl);bx(x,-.392,.085,.030,.030,.05,dark,.003);tube([(x,-.395,.14),(x*.7,-.375,.135),(x*.5,-.355,.11)],.0028,dark)
    return collect(b)
def rkayak(night=False):
    ye=worn('#c9971f',.55,0,.08,'#5e4a1c',.22,scale=12,emit=0);dk=worn('#1b1d20',.8)
    def b():
        S=[];n=36
        for i in range(n+1):
            t=i/n*2-1;w=.050*(1-abs(t)**2.1)+.001;z=.045*(abs(t)**3.4);h=.046*(1-t*t*.45);S.append([(w*math.cos(a*math.pi/8),t*.43,.025+z+h*.5*(1+math.sin(a*math.pi/8)*(1.1 if a<8 else .8))) for a in range(16)])
        loft(S,ye)
        bpy.ops.mesh.primitive_torus_add(major_radius=.028,minor_radius=.0036,location=(0,-.035,.076));o=bpy.context.object;o.scale=(1,2.0,1);o.data.materials.append(dk);cy(0,-.035,.074,.027,.004,mat('#060707',.95),0).scale=(1,2.0,1);bx(0,-.055,.078,.036,.022,.006,dk,.003)
        for y in(.15,.19,.23):
            for s in(-1,1):tube([(-.030*s,y-.014,.074),(.030*s,y+.014,.074)],.0012,dk,smooth=False)
        cy(0,.12,.075,.015,.004,dk,.001);cy(0,-.22,.076,.018,.004,dk,.001);tube([(.045,-.10,.055),(.052,.0,.05),(.046,.12,.055)],.0014,dk)
    return collect(b)
